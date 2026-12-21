#!/bin/bash
# qtcloud-operation API 网关部署脚本（幂等）——将请求转发到 FC。
#
# 用法：
#   export ALIYUN_ACCESS_KEY_ID=...
#   export ALIYUN_ACCESS_KEY_SECRET=...
#   QTCLOUD_OPERATION_FC=https://<fc-fn>.<region>.fcapp.run bash scripts/api-gateway/deploy.sh
#
# 对外路径统一为 /qtcloud-operation/{feedbacks,stories,relations,rules,healthz}，provider 后端为 /{feedbacks,stories,relations,rules,healthz}。
#
# 鉴权头必须显式透传：API 网关默认不透传 Authorization，需声明 RequestParameter
# (Location=HEAD) 并用 ServiceParametersMap 映射到后端同名头，否则 provider 收不到凭据。
#
# 两个已知坑（改脚本时别踩）：
#   1. modify-api 是全量替换：未传的参数集合会被清空。所以对已存在的 API 一律用
#      modify-api 推送完整期望配置，而不是「路径没变就跳过」。
#   2. modify-api 不传 --auth-type 会把 AuthType 默认改成 APP，网关转而要求 X-Ca-Key。
#      必须显式 --auth-type ANONYMOUS。切勿同时传 --app-code-auth-type（CLI 参数串味会
#      报 InvalidappCodeAuthType）。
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

# 每行：ApiName|方法|请求路径|后端路径|是否需要鉴权头(1/0)
APIS=(
  "qtcloud-operation-healthz|GET|/qtcloud-operation/healthz|/healthz|0"
  "qtcloud-operation-feedbacks|GET|/qtcloud-operation/feedbacks|/feedbacks|0"
  "qtcloud-operation-feedbacks-post|POST|/qtcloud-operation/feedbacks|/feedbacks|1"
  "qtcloud-operation-feedback-detail|GET|/qtcloud-operation/feedbacks/{id}|/feedbacks/{id}|0"
  "qtcloud-operation-feedback-detail-put|PUT|/qtcloud-operation/feedbacks/{id}|/feedbacks/{id}|1"
  "qtcloud-operation-feedback-detail-delete|DELETE|/qtcloud-operation/feedbacks/{id}|/feedbacks/{id}|1"
  "qtcloud-operation-stories|GET|/qtcloud-operation/stories|/stories|0"
  "qtcloud-operation-stories-post|POST|/qtcloud-operation/stories|/stories|1"
  "qtcloud-operation-story-detail|GET|/qtcloud-operation/stories/{id}|/stories/{id}|0"
  "qtcloud-operation-story-detail-put|PUT|/qtcloud-operation/stories/{id}|/stories/{id}|1"
  "qtcloud-operation-story-detail-delete|DELETE|/qtcloud-operation/stories/{id}|/stories/{id}|1"
  "qtcloud-operation-relations|GET|/qtcloud-operation/relations|/relations|0"
  "qtcloud-operation-relations-post|POST|/qtcloud-operation/relations|/relations|1"
  "qtcloud-operation-relation-detail|GET|/qtcloud-operation/relations/{id}|/relations/{id}|0"
  "qtcloud-operation-relation-detail-delete|DELETE|/qtcloud-operation/relations/{id}|/relations/{id}|1"
  "qtcloud-operation-rules|GET|/qtcloud-operation/rules|/rules|0"
  "qtcloud-operation-rules-post|POST|/qtcloud-operation/rules|/rules|1"
  "qtcloud-operation-rule-detail|GET|/qtcloud-operation/rules/{id}|/rules/{id}|0"
  "qtcloud-operation-rule-detail-put|PUT|/qtcloud-operation/rules/{id}|/rules/{id}|1"
  "qtcloud-operation-rule-detail-delete|DELETE|/qtcloud-operation/rules/{id}|/rules/{id}|1"
)

# 鉴权头映射（固定三段，供 modify/create 复用）
REQ_PARAMS='[{"ApiParameterName":"Authorization","Location":"HEAD","ParameterType":"String","Required":"OPTIONAL","DefaultValue":""}]'
SVC_PARAMS='[{"ServiceParameterName":"Authorization","Location":"HEAD","ParameterType":"STRING","ParameterCatalog":"REQUEST"}]'
SVC_MAP='[{"ServiceParameterName":"Authorization","RequestParameterName":"Authorization"}]'

for entry in "${APIS[@]}"; do
  IFS='|' read -r name method reqpath svcpath need_auth <<< "$entry"
  SUMMARY=$(aliyun_retry aliyun cloudapi DescribeApis --GroupId "$GROUP_ID" --ApiName "$name" --PageNumber 1 --PageSize 100)
  API_ID=$(printf '%s' "$SUMMARY" | python3 -c "
import json,sys
d=json.load(sys.stdin)
for a in d.get('ApiSummarys',{}).get('ApiSummary',[]):
    if a['ApiName']=='$name': print(a['ApiId']); break
" || true)

  REQ="{\"RequestProtocol\":\"HTTPS\",\"RequestHttpMethod\":\"$method\",\"RequestPath\":\"$reqpath\",\"BodyFormat\":\"STREAM\"}"
  SVC="{\"ServiceProtocol\":\"HTTP\",\"ServiceAddress\":\"$QTCLOUD_OPERATION_FC\",\"ServicePath\":\"$svcpath\",\"ServiceHttpMethod\":\"$method\",\"Mock\":\"FALSE\",\"ContentTypeCatagory\":\"CLIENT\",\"ServiceTimeout\":60}"

  # 是否需要鉴权头对应的三个可选参数
  if [ "$need_auth" = "1" ]; then
    PARAMS_ARGS=(--request-parameters "$REQ_PARAMS" --service-parameters "$SVC_PARAMS" --service-parameters-map "$SVC_MAP")
  else
    PARAMS_ARGS=()
  fi

  if [ -n "$API_ID" ]; then
    # 已存在：全量推送期望配置（modify-api 全量替换，必须显式 ANONYMOUS）
    aliyun_retry aliyun cloudapi modify-api \
      --group-id "$GROUP_ID" --api-id "$API_ID" --api-name "$name" \
      --visibility PUBLIC --auth-type ANONYMOUS \
      --request-config "$REQ" --service-config "$SVC" ${PARAMS_ARGS[@]+"${PARAMS_ARGS[@]}"} > /dev/null
    echo "modified api: $name ($API_ID)"
  else
    CREATE_PARAMS_ARGS=()
    if [ "$need_auth" = "1" ]; then
      CREATE_PARAMS_ARGS=(--request-parameters "$REQ_PARAMS" --service-parameters "$SVC_PARAMS" --service-parameters-map "$SVC_MAP")
    fi
    API_ID=$(aliyun_retry aliyun cloudapi create-api \
      --group-id "$GROUP_ID" --api-name "$name" --description "$name" \
      --request-config "$REQ" --service-config "$SVC" \
      --visibility PUBLIC --auth-type ANONYMOUS --result-type JSON --result-sample '{}' \
      ${CREATE_PARAMS_ARGS[@]+"${CREATE_PARAMS_ARGS[@]}"} |
      python3 -c "import json,sys; print(json.load(sys.stdin)['ApiId'])")
    echo "created api: $name ($API_ID)"
  fi

  aliyun_retry aliyun cloudapi DeployApi --GroupId "$GROUP_ID" --ApiId "$API_ID" --StageName RELEASE --Description "deploy.sh" > /dev/null 2>&1 || true
done

echo "DONE"
