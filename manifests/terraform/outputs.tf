output "fc_function_name" {
  description = "函数计算函数名"
  value       = alicloud_fcv3_function.this.function_name
}

output "fc_http_url" {
  description = "FC HTTP 触发器公网地址（API 网关接入前的直连入口）"
  value       = try(alicloud_fcv3_trigger.http.http_trigger[0].url_internet, "尚未创建")
}

output "api_gateway_routes" {
  description = "API 网关（传统网关组 qtcloud）审计记录：路由手动配置，不进 state"
  value = [
    "/qtcloud-operation/healthz",
    "/qtcloud-operation/feedbacks",
    "/qtcloud-operation/feedbacks/{id}",
  ]
}
