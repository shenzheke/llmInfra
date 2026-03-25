# llmInfra 实验仓库

本仓库提供一个可复现实验：
- API Key 多租户认证
- Redis 按租户限流
- Mock LLM 响应
- Ingress 对外统一入口
- Tekton Pipeline 自动部署

## 目录
- `docs/experiment-design.md`: 实验方案与验收指标
- `k8s/base`: K8s 基础资源（kustomize）
- `tekton/pipeline.yaml`: Tekton 部署流水线
- `scripts/validate.sh`: 冒烟与功能验证脚本

## 快速使用
```bash
kubectl apply -k k8s/base
bash scripts/validate.sh
```
