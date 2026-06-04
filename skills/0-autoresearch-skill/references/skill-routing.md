# Skill Routing: When to Use Which Domain Skill

The autoresearch skill orchestrates — domain skills execute. This reference maps research activities to the skills library.

## Routing Principle

When you encounter a domain-specific task during research, search the skills library for the right tool. Read the SKILL.md of the relevant skill before starting — it contains workflows, common issues, and production-ready code examples.

## Complete Routing Map

### Data and Preprocessing

| Task | Skill |
|---|---|
| Large-scale data processing | Ray Data |
| Data curation and filtering | NeMo Curator |
| Custom tokenizer training | HuggingFace Tokenizers |
| Subword tokenization | SentencePiece |

### Model Architecture and Training

| Task | Skill |
|---|---|
| Large-scale pretraining | Use `accelerate` with DeepSpeed/FSDP backend |
| Standard training recipes | ml-training-recipes |
| Small-scale pretraining | ml-training-recipes |

### Fine-tuning

| Task | Skill |
|---|---|
| PEFT methods (LoRA/QLoRA) | peft |
| RL-based fine-tuning (SFT/DPO/PPO/GRPO) | trl-fine-tuning |
| Distributed fine-tuning | accelerate |

### Post-training (RL / Alignment)

| Task | Skill |
|---|---|
| PPO, DPO, SFT, GRPO pipelines | trl-fine-tuning |

### Interpretability

| Task | Skill |
|---|---|
| Transformer circuit analysis | TransformerLens |
| Sparse autoencoder training | SAELens |
| Intervention experiments | NNsight |
| Causal tracing | Pyvene |

### Distributed Training

| Task | Skill |
|---|---|
| Multi-GPU / distributed training | accelerate |

### Evaluation

| Task | Skill |
|---|---|
| Standard LLM benchmarks | lm-evaluation-harness |
| NeMo-integrated evaluation | NeMo Evaluator |
| Custom eval tasks | Inspect AI |

### Inference and Serving

| Task | Skill |
|---|---|
| High-throughput serving | vLLM |
| NVIDIA-optimized inference | TensorRT-LLM |
| CPU / edge inference | llama.cpp |
| Structured generation serving | SGLang |

### Experiment Tracking

| Task | Skill |
|---|---|
| Full experiment tracking | Weights & Biases |
| Open-source tracking | MLflow |
| Training visualization | TensorBoard |

### Optimization Techniques

| Task | Skill |
|---|---|
| Efficient attention | flash-attention |
| 4/8-bit quantization | bitsandbytes |

### Safety and Alignment

| Task | Skill |
|---|---|
| Constitutional AI training | Constitutional AI |
| Content safety classification | LlamaGuard |
| Guardrail pipelines | NeMo Guardrails |
| Prompt injection detection | Prompt Guard |

### Infrastructure

| Task | Skill |
|---|---|
| Serverless GPU compute | Modal |
| Multi-cloud orchestration | SkyPilot |
| GPU cloud instances | Lambda Labs |

### Agents and RAG

| Task | Skill |
|---|---|
| Agent pipelines | LangChain |
| Knowledge retrieval agents | LlamaIndex |
| Lightweight agents | Smolagents |
| Claude-based agents | Claude Agent SDK |
| Vector store (local) | Chroma |
| Vector similarity search | FAISS |
| Text embeddings | Sentence Transformers |
| Managed vector DB | Pinecone |
| Scalable vector DB | Milvus |

### Prompt Engineering and Structured Output

| Task | Skill |
|---|---|
| Prompt optimization | dspy |
| Structured LLM output | instructor |

### Multimodal

| Task | Skill |
|---|---|
| Vision-language models | CLIP |
| Speech recognition | Whisper |
| Visual instruction tuning | LLaVA |
| Vision-language (Qwen) | Qwen2-VL |
| Vision-language (Mistral) | Pixtral |
| Visual understanding | Florence-2 |
| Document retrieval | ColPali |

### Observability

| Task | Skill |
|---|---|
| LLM tracing and debugging | LangSmith |
| LLM observability platform | Phoenix |

### Emerging Techniques

| Task | Skill |
|---|---|
| Mixture of Experts training | MoE Training |
| Combining trained models | Model Merging |
| Extended context windows | Long Context |
| Faster inference via drafting | Speculative Decoding |
| Teacher-student compression | Knowledge Distillation |
| Reducing model size | Model Pruning |

### Research Output

| Task | Skill |
|---|---|
| Generate research ideas | Research Ideation |
| Write publication-ready paper | ML Paper Writing |

## Common Research Workflows

### "I need to fine-tune a model and evaluate it"

1. Use `peft` for LoRA/QLoRA fine-tuning
2. Use `trl-fine-tuning` for RL alignment
3. Use `lm-evaluation-harness` for standard benchmarks
4. Track with W&B, MLflow, or TensorBoard

### "I need to understand what the model learned"

1. Use TransformerLens for circuit-level analysis
2. Train SAEs with SAELens for feature-level understanding
3. Run interventions with NNsight or Pyvene

### "I need to do RL training"

1. Use `trl-fine-tuning` for standard PPO/DPO/SFT/GRPO
2. Distributed training with `accelerate`

### "I need to run experiments on cloud GPUs"

1. Modal for quick serverless runs
2. SkyPilot for multi-cloud optimization
3. Lambda Labs for dedicated instances

## Finding Skills

If you're not sure which skill to use:

```bash
# Search by keyword in skill descriptions
grep -l "keyword" ~/.claude/skills/*/SKILL.md
```

Or search the skills directory directly.
