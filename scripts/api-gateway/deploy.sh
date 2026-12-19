#!/bin/bash
# qtcloud-operation API 网关部署脚本（幂等）——将请求转发到 FC。
#
# 用法：
#   export ALIYUN_ACCESS_KEY_ID=...
#   export ALIYUN_ACCESS_KEY_SECRET=...
#   QTCLOUD_OPERATION_FC=https://<fc-fn>.<region>.fcapp.run bash scripts/api-gateway/deploy.sh
#
# 对外路径统一为 /qtcloud-operation/{feedbacks,healthz}，provider 后端为 /{feedbacks,healthz}。
# API 网关不允许修改已发布 API 的请求路径，同名路径变化时删除重建。
set -euo pipefail

GROUP_NAME=qtcloud
REGION=cn-hangzhou

# 后端 FC 地址（从 terraform output fc_http_url 获取，或用环境变量覆盖）
QTCLOUD_OPERATION_FC="${QTCLOUD_OPERATION_FC:?请设置 QTCLOUD_OPERATION_FC（terraform output -raw fc_http_url）}"

aliyun_retry() {
  local out
  for i in $(seq 1 8); do
    out=$("$@" 2>&1) && ! echo "$out" | grep -q "i/o timeout\|lookup" && { echo "$out"; return 0; }
    sleep 2
  done
  echo "FAILED: $*" >&2
  return 1
}

GROUP_ID=$(aliyun_retry aliyun cloudapi DescribeApiGroups --PageNumber 1 --PageSize 100 |
  python3 -c "
import json,sys
d=json.load(sys.stdin)
for g in d.get('ApiGroupAttributes',{}).get('ApiGroupAttribute',[]):
    if g['GroupName']=='$GROUP_NAME': print(g['GroupId'])
" || true)
if [ -z "$GROUP_ID" ]; then
  echo "ERROR: group $GROUP_NAME not found"
  exit 1
fi
echo "group: $GROUP_ID"

# 每行：ApiName|方法|请求路径|后端路径
APIS=(
  "qtcloud-operation-healthz|GET|/qtcloud-operation/healthz|/healthz"
  "qtcloud-operation-feedbacks|GET|/qtcloud-operation/feedbacks|/feedbacks"
  "qtcloud-operation-feedbacks-post|POST|/qtcloud-operation/feedbacks|/feedbacks"
  "qtcloud-operation-feedback-detail|GET|/qtcloud-operation/feedbacks/{id}|/feedbacks/{id}"
  "qtcloud-operation-feedback-detail-put|PUT|/qtcloud-operation/feedbacks/{id}|/feedbacks/{id}"
  "qtcloud-operation-feedback-detail-delete|DELETE|/qtcloud-operation/feedbacks/{id}|/feedbacks/{id}"
)

for entry in "${APIS[@]}"; do
  IFS='|' read -r name method reqpath svcpath <<< "$entry"
  SUMMARY=$(aliyun_retry aliyun cloudapi DescribeApis --GroupId "$GROUP_ID" --ApiName "$name" --PageNumber 1 --PageSize 100)
  ROWS=$(printf '%s' "$SUMMARY" | python3 -c "
import json,sys
d=json.load(sys.stdin)
for a in d.get('ApiSummarys',{}).get('ApiSummary',[]):
    if a['ApiName']=='$name': print(f\"{a['ApiId']}|{a.get('ApiPath','')}\")
" || true)

  API_ID=""
  API_PATH=""
  while IFS='|' read -r id path; do
    if [ -n "$id" ]; then
      API_ID="$id"
      API_PATH="$path"
      break
    fi
  done <<< "$ROWS"

  REQ="{\"RequestProtocol\":\"HTTPS\",\"RequestHttpMethod\":\"$method\",\"RequestPath\":\"$reqpath\",\"BodyFormat\":\"STREAM\"}"
  SVC="{\"ServiceProtocol\":\"HTTP\",\"ServiceAddress\":\"$QTCLOUD_OPERATION_FC\",\"ServicePath\":\"$svcpath\",\"ServiceHttpMethod\":\"$method\",\"Mock\":\"FALSE\",\"ContentTypeCatagory\":\"CLIENT\",\"ServiceTimeout\":60}"

  if [ -n "$API_ID" ] && [ "$API_PATH" = "$reqpath" ]; then
    echo "api unchanged: $name ($API_ID)"
  else
    if [ -n "$API_ID" ]; then
      echo "delete api: $name ($API_ID) [$API_PATH -> $reqpath]"
      aliyun_retry aliyun cloudapi AbolishApi --GroupId "$GROUP_ID" --ApiId "$API_ID" --StageName RELEASE > /dev/null 2>&1 || true
      sleep 2
      aliyun_retry aliyun cloudapi DeleteApi --GroupId "$GROUP_ID" --ApiId "$API_ID" > /dev/null
      sleep 2
      API_ID=""
    fi
    API_ID=$(aliyun_retry aliyun cloudapi CreateApi \
      --GroupId "$GROUP_ID" --ApiName "$name" --Description "$name" \
      --RequestConfig "$REQ" --ServiceConfig "$SVC" \
      --Visibility PUBLIC --AuthType ANONYMOUS --ResultType JSON --ResultSample '{}' |
      python3 -c "import json,sys; print(json.load(sys.stdin)['ApiId'])")
    echo "created api: $name ($API_ID)"
  fi

  aliyun_retry aliyun cloudapi DeployApi --GroupId "$GROUP_ID" --ApiId "$API_ID" --StageName RELEASE --Description "deploy.sh" > /dev/null 2>&1 || true
done

echo "DONE"
