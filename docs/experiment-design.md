# LLM API Key + 限流 + 多租户实验设计（K8s / 无 GPU）

## 1. 实验目标
在 **3 Master + 3 Worker** 的 Kubernetes 集群上（节点规格：**80 vCPU / 64 GB RAM / 无 GPU**），验证以下能力：

1. API Key 认证（多租户）
2. Redis 按租户限流（QPS 与突发）
3. 模拟 LLM 返回结果（可观测延迟与成功率）
4. 通过 Ingress 暴露统一入口
5. 使用 Tekton Pipeline 完成构建与部署

## 2. 验收标准（SLO / QoS）

### 2.1 功能正确性
- 未携带 API Key：返回 `401`
- API Key 无效：返回 `403`
- 有效 API Key 但超限：返回 `429`
- 有效 API Key 且未超限：返回 `200`，且 body 中包含租户ID与模拟结果

### 2.2 性能与质量保证（建议初始门槛）
- 单租户在配置限额内：
  - 成功率 `>= 99.5%`
  - P95 延迟 `< 300ms`
- 多租户混部：
  - 任一租户不应因其他租户超流而被明显拖垮（隔离性）
  - Redis CPU 使用率稳定，无持续抖动导致大量误杀

### 2.3 稳定性
- 持续压测 30 分钟，服务无重启风暴
- 网关与 Mock LLM Pod 重建后 2 分钟内恢复到基线 SLA

## 3. 实验架构

```text
Client
  ↓
Ingress (Nginx)
  ↓
API Gateway (FastAPI)
  ↓
Redis (Rate Limit by tenant)
  ↓
Mock LLM Service
```

## 4. 测试租户与套餐映射

| 租户 | API Key | 套餐 | 限流策略（令牌桶） |
|---|---|---|---|
| tenant-a | key-a-basic | Basic | 10 req/s, burst 20 |
| tenant-b | key-b-pro | Pro | 50 req/s, burst 100 |
| tenant-c | key-c-enterprise | Enterprise | 100 req/s, burst 200 |

> 建议把 key 与套餐映射放在配置中心/数据库，本实验阶段可用网关环境变量或 ConfigMap 模拟。

## 5. 观测指标

### 5.1 业务指标
- `requests_total{tenant,status_code}`
- `rate_limit_reject_total{tenant}`
- `latency_ms_bucket{tenant}`

### 5.2 资源指标
- Gateway / Redis / Mock LLM：CPU、内存、重启次数
- Ingress：4xx/5xx 比例

### 5.3 结果记录
输出以下报表：
1. 每租户吞吐与成功率
2. 每租户 P50/P95/P99 延迟
3. 429 比率（是否符合套餐预期）
4. 异常时间段与对应 Pod/节点资源波动

## 6. 实验步骤

### 阶段 A：部署与冒烟
1. 执行 Tekton Pipeline（见 `tekton/pipeline.yaml`）
2. 验证资源就绪：`kubectl get pods -n llm-lab`
3. 验证 Ingress：`curl http://$HOST/v1/chat`

### 阶段 B：功能验证
1. 无 API Key 请求，期望 `401`
2. 无效 API Key 请求，期望 `403`
3. 有效 API Key 请求，期望 `200`
4. 对 Basic 套餐发 50rps 压测，期望出现稳定 `429`

### 阶段 C：多租户压测
1. 并行压测：
   - tenant-a: 20 rps
   - tenant-b: 60 rps
   - tenant-c: 120 rps
2. 观测：各租户成功率、延迟、429 比例
3. 判断是否满足隔离性与公平性

### 阶段 D：故障注入（可选）
1. 重启 Redis Pod，观察恢复时间
2. 删除一个 Gateway Pod，观察 Ingress 错误率尖峰是否可控

## 7. 风险与优化建议
- Redis 单点风险：建议生产使用 Redis Sentinel/Cluster
- API Key 明文风险：建议接入 KMS + Secret Manager
- 配额升级动态生效：建议从静态配置升级为 DB + 缓存热更新
- 进一步 QoS：可增加每租户并发上限、超时熔断与优先级队列
