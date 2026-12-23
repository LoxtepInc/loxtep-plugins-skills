<!-- GENERATED FILE -- single source: loxtep/scripts/plugins-skills-generate-skills.mjs. From the loxtep root run `PLUGINS_SKILLS_ROOT=<plugins-skills> node scripts/sync-skills-to-plugins-skills.mjs` (or that generator with PLUGINS_SKILLS_ROOT set). Do not edit client copies; do not run sibling scripts/generate-skills.mjs. -->

# LLM Engineering & Fine-Tuning: Complete Curriculum

## From Zero to Advanced — Plain Language, Real Understanding

---

## Module 1: Foundations

### 1.1 What is an LLM?

Think of a Large Language Model like a very well-read person who has read
billions of pages of text. They didn't memorize it word-for-word — instead, they
learned _patterns_. Patterns of how words follow other words, how ideas connect,
how questions get answered.

An LLM is a computer program that has learned these patterns from massive
amounts of text. When you give it a prompt (a question or instruction), it
predicts what text should come next, one piece at a time.

**Daily-life analogy:** Autocomplete on your phone, but scaled up a million
times. Your phone predicts the next word. An LLM predicts the next _paragraph_
(or page, or essay) based on everything it learned during training.

**Key insight:** LLMs don't "know" things the way you know your birthday. They
have statistical patterns about what text tends to follow what other text. This
is why they can be confidently wrong (hallucinate).

---

### 1.2 Tokens & Tokenization

**What's a token?**

A token is the smallest piece of text that the model works with. It's NOT always
a whole word.

- "hello" = 1 token
- "unbelievable" = might be 3 tokens: "un" + "believ" + "able"
- "ChatGPT" = might be 2 tokens: "Chat" + "GPT"
- A space before a word is often part of the token: " the" (space+the = 1 token)

**Why not just use whole words?**

Because there are millions of possible words (including typos, names, code,
other languages). Tokens let the model handle ANY text with a fixed vocabulary
of ~30,000-100,000 pieces.

**Daily-life analogy:** LEGO bricks. You don't need a unique brick for every
possible shape — you combine a limited set of standard bricks to build anything.
Tokens are the LEGO bricks of language.

**Tokenization** is the process of chopping text into tokens. Different models
use different tokenizers:

- GPT-4 uses ~100k token vocabulary
- Llama uses ~32k token vocabulary
- More tokens in vocabulary = each token represents more text = fewer tokens
  needed

```python
# Example: See how text gets tokenized
import tiktoken
enc = tiktoken.encoding_for_model("gpt-4")
tokens = enc.encode("Hello, how are you today?")
print(tokens)  # [9906, 11, 1268, 527, 499, 3432, 30]
print(len(tokens))  # 7 tokens for 6 words
```

**Why this matters:**

- You pay per token (API costs)
- Models have token limits (context window)
- Some languages use more tokens per word than English (less efficient)

---

### 1.3 Context Windows

**What's a context window?**

The context window is the model's "working memory" — the maximum amount of text
it can see at once (your input + its output combined).

- GPT-4: 128k tokens (~300 pages of text)
- Claude: 200k tokens (~500 pages)
- Llama 3: 8k-128k tokens depending on version
- Gemini: up to 1M tokens

**Daily-life analogy:** Imagine reading a book, but you can only keep N pages
visible at a time. Once you exceed that, the earliest pages disappear. The model
literally cannot "see" text outside its context window.

**Why this matters:**

- Long documents may not fit in one request
- The model can "forget" instructions if they're too far back
- Bigger context window ≠ better understanding (attention degrades over
  distance)

**Practical tip:** Even with a 128k window, models perform best when the most
important information is at the beginning or end of the context (the "lost in
the middle" problem).

---

### 1.4 Embeddings

**What's an embedding?**

An embedding is a way to represent text as a list of numbers (a vector) that
captures its _meaning_.

- "king" → [0.2, 0.8, -0.1, 0.5, ...] (maybe 1536 numbers)
- "queen" → [0.2, 0.8, -0.1, 0.4, ...] (very similar numbers!)
- "banana" → [-0.7, 0.1, 0.9, -0.3, ...] (very different numbers)

**Daily-life analogy:** GPS coordinates. "Paris" and "Lyon" have similar
coordinates (both in France). "Paris" and "Tokyo" have very different
coordinates. Embeddings are like "meaning coordinates" — similar meanings are
close together in this number space.

**Why this matters:**

- Search: Find documents with similar _meaning_ (not just matching words)
- Clustering: Group similar concepts together automatically
- RAG: Retrieve relevant context for the model (more on this later)
- Classification: Determine what category text belongs to

```python
# Example: Get embeddings and compare similarity
from openai import OpenAI
client = OpenAI()

def get_embedding(text):
    response = client.embeddings.create(input=text, model="text-embedding-3-small")
    return response.data[0].embedding

# These will be close in embedding space:
emb1 = get_embedding("The cat sat on the mat")
emb2 = get_embedding("A feline rested on the rug")

# This will be far away:
emb3 = get_embedding("Stock prices rose 5% today")
```

---

### 1.5 Transformers & Attention

**What's a Transformer?**

The Transformer is the architecture (the blueprint) that all modern LLMs are
built on. Invented in 2017 by Google researchers. Before Transformers, AI
processed text one word at a time (slow, forgot long-range connections).

**The key innovation: Attention**

**Daily-life analogy:** You're at a party with 20 conversations happening. When
someone says "she," your brain automatically _attends to_ the right person being
discussed — not every "she" ever mentioned. That's attention.

In a Transformer, every token can "look at" every other token in the context and
decide how much to pay attention to each one. This happens in parallel (fast!)
and in multiple "heads" (different aspects of meaning simultaneously).

```
Input: "The bank by the river was steep"

Attention for "bank":
  "river" → HIGH attention (helps disambiguate: riverbank, not financial bank)
  "steep" → HIGH attention (confirms: physical terrain)
  "The" → LOW attention (not very informative)
```

**Self-attention** = each token attends to all other tokens in the same
sequence. **Multi-head attention** = multiple attention patterns running in
parallel (one head might track grammar, another tracks meaning, another tracks
position).

**Why this matters:**

- Transformers can process all tokens in parallel (fast on GPUs)
- Attention lets them understand long-range dependencies
- The quality of attention patterns = the quality of the model's understanding

---

### 1.6 Parameters

**What are parameters?**

Parameters are the numbers inside the model that were learned during training.
They're the model's "knowledge" encoded as weights and biases in the neural
network.

- GPT-4: rumored ~1.8 trillion parameters
- Llama 3 70B: 70 billion parameters
- Llama 3 8B: 8 billion parameters
- Phi-3 Mini: 3.8 billion parameters

**Daily-life analogy:** Think of parameters like the synapses in a brain. More
synapses = more capacity to store patterns. A 70B model has 70 billion
"connection strengths" that were tuned during training.

**More parameters = ?**

- Generally more capable (can learn more complex patterns)
- Requires more memory (VRAM) to run
- Slower inference (more computation per token)
- More expensive to train
- NOT always better (a well-trained small model can beat a poorly-trained large
  one)

**The parameter count tells you:**

- How much GPU memory you need (roughly: 2 bytes per parameter in fp16)
- 7B model ≈ 14GB VRAM minimum
- 70B model ≈ 140GB VRAM minimum (without quantization)

---

### 1.7 Training vs. Inference

**Training** = Teaching the model. Showing it billions of text examples and
adjusting its parameters to predict text better. This is expensive, slow, and
done once (or rarely).

**Inference** = Using the model. Giving it a prompt and getting a response. This
is what happens every time you chat with ChatGPT.

| Aspect      | Training                   | Inference                 |
| ----------- | -------------------------- | ------------------------- |
| Goal        | Learn patterns from data   | Apply learned patterns    |
| Cost        | $millions for large models | $0.001-$0.10 per request  |
| Time        | Weeks to months            | Milliseconds to seconds   |
| Hardware    | Thousands of GPUs          | 1-8 GPUs (or even CPU)    |
| Frequency   | Once (or periodic updates) | Millions of times per day |
| Data needed | Terabytes of text          | Just your prompt          |

**Daily-life analogy:**

- Training = going to medical school (years, expensive, done once)
- Inference = seeing a patient (quick, uses what you learned)

**Pre-training** = The initial massive training on internet text (learns
language) **Fine-tuning** = Additional training on specific data (learns a
specialty) **Inference** = Answering questions using what was learned

---

### 1.8 Open-Source vs. Closed-Source Models

**Closed-source** (proprietary):

- GPT-4, Claude, Gemini
- You access via API only
- Can't see the weights, can't modify, can't self-host
- Usually highest quality
- Pay per token, data goes to their servers

**Open-source** (or open-weight):

- Llama, Mistral, Qwen, Gemma, Phi
- You can download the model weights
- Run locally on your own hardware
- Fine-tune for your specific use case
- No per-token cost (just hardware cost)
- Your data stays private

| Factor        | Closed-Source         | Open-Source           |
| ------------- | --------------------- | --------------------- |
| Quality       | Generally highest     | Catching up fast      |
| Privacy       | Data sent to provider | Stays on your machine |
| Cost at scale | Expensive (per-token) | Fixed hardware cost   |
| Customization | Limited (prompting)   | Full (fine-tuning)    |
| Maintenance   | Provider handles it   | You handle updates    |
| Latency       | Network + compute     | Just compute          |

**When to use which:**

- Closed: Prototyping, low volume, need best quality, don't want to manage infra
- Open: Production at scale, privacy requirements, need customization,
  cost-sensitive

---

### Module 1 Summary

| Concept        | One-Sentence Mental Model                                          |
| -------------- | ------------------------------------------------------------------ |
| LLM            | A pattern-matching engine trained on text, predicts next tokens    |
| Token          | The LEGO brick of language — smallest unit the model sees          |
| Context Window | The model's working memory — everything it can see at once         |
| Embedding      | GPS coordinates for meaning — similar ideas are nearby             |
| Transformer    | The architecture that lets every word attend to every other        |
| Attention      | The mechanism that decides what's relevant to what                 |
| Parameters     | The learned numbers — more = more capacity but more cost           |
| Training       | Teaching (expensive, rare) vs. Inference = using (cheap, constant) |
| Open vs Closed | Download & control vs. API & convenience                           |

**Beginner mistakes to avoid:**

- Thinking LLMs "understand" like humans (they pattern-match)
- Ignoring token costs (they add up fast at scale)
- Assuming bigger model = always better (often a smaller fine-tuned model wins)
- Sending sensitive data to closed-source APIs without considering privacy

**Exercise:** Use the tiktoken library to tokenize 10 different sentences.
Notice how code, numbers, and non-English text use more tokens per character.
Calculate the cost of processing a 10-page document with GPT-4 pricing.

---

## Module 2: Datasets & Training

### 2.1 How Models Learn (Training Basics)

**Pre-training objective:** Predict the next token.

The model sees: "The capital of France is \_\_\_" Correct answer: "Paris" If it
guesses wrong, adjust parameters slightly to make "Paris" more likely next time.
Repeat this billions of times across terabytes of text.

That's it. The entire magic of LLMs comes from next-token prediction at massive
scale. The model learns grammar, facts, reasoning, code, and more — all as a
side effect of getting better at predicting what comes next.

**Daily-life analogy:** A child learning language by exposure. They hear
thousands of sentences and gradually learn patterns — without anyone explicitly
teaching grammar rules.

---

### 2.2 SFT Datasets (Supervised Fine-Tuning)

**What:** Pairs of (instruction, desired response) that teach the model to
follow instructions.

**Format:**

```json
{
  "instruction": "Summarize this article in 3 bullet points",
  "input": "The article text goes here...",
  "output": "• Point 1\n• Point 2\n• Point 3"
}
```

**Daily-life analogy:** Flash cards. "Question on front, answer on back." You
show the model thousands of these and it learns the pattern of "when asked X,
respond like Y."

**Where SFT datasets come from:**

- Human annotators write instruction-response pairs
- Existing Q&A datasets (StackOverflow, documentation)
- Synthetic generation (use a strong model to create training data)
- Converted from other formats (turn documents into Q&A pairs)

**Quality > Quantity:** 1,000 high-quality examples often beat 100,000 sloppy
ones.

---

### 2.3 Instruction Tuning

**What:** The process of fine-tuning a pre-trained model on
instruction-following data so it becomes a helpful assistant (instead of just a
text completer).

**Before instruction tuning:**

- Input: "What is the capital of France?"
- Output: "What is the capital of Germany? What is the capital of Spain?" (just
  continues the pattern)

**After instruction tuning:**

- Input: "What is the capital of France?"
- Output: "The capital of France is Paris."

**This is what turns a raw language model into ChatGPT.** The base model
(GPT-4-base) is just a text predictor. Instruction tuning makes it an assistant.

---

### 2.4 Preference Datasets (for RLHF/DPO)

**What:** Pairs of responses where a human (or AI) has marked which one is
better.

**Format:**

```json
{
  "prompt": "Explain quantum computing simply",
  "chosen": "Think of regular computers as...(good explanation)",
  "rejected": "Quantum computing utilizes superposition of qubits...(too jargony)"
}
```

**Daily-life analogy:** A/B testing for text. "Here are two answers — which one
do you prefer?" Thousands of these preferences teach the model what humans
consider "good."

**Why needed:** SFT teaches the model _what_ to say. Preference data teaches it
_how_ to say it (tone, helpfulness, safety, conciseness).

---

### 2.5 Synthetic Datasets

**What:** Training data generated by AI models rather than humans.

**Why:** Human-written data is expensive and slow. A strong model (like GPT-4)
can generate training data for a smaller model.

**Common patterns:**

1. Use GPT-4 to generate instruction-response pairs → train a 7B model on them
2. Use GPT-4 to rewrite/improve existing responses → create preference pairs
3. Use GPT-4 to generate diverse variations of a small seed dataset

**Risks:**

- "Model collapse" — if you only train on AI-generated data, quality degrades
- Inherited biases from the teacher model
- Potential legal issues (some model licenses prohibit this)

**Best practice:** Mix synthetic data with real human data. Use synthetic for
volume, human for quality anchoring.

---

### 2.6 Data Curation & Cleaning

**The #1 rule of fine-tuning: Garbage in = garbage out.**

**What to clean:**

- Remove duplicates (exact and near-duplicates)
- Fix formatting inconsistencies
- Remove toxic/harmful content (unless training a safety classifier)
- Remove factually incorrect examples
- Ensure consistent instruction format
- Remove examples that are too short to be useful
- Remove examples where the response doesn't match the instruction

**Quality signals to check:**

- Response actually answers the question
- Response is the right length (not too short, not padded)
- Response uses consistent formatting
- No contradictions within the dataset
- Diverse topics and difficulty levels

```python
# Simple deduplication example
import hashlib

def deduplicate(dataset):
    seen = set()
    unique = []
    for item in dataset:
        h = hashlib.md5(item['output'].encode()).hexdigest()
        if h not in seen:
            seen.add(h)
            unique.append(item)
    return unique
```

---

### 2.7 Dataset Formatting

Different training frameworks expect different formats:

**Alpaca format:**

```json
{ "instruction": "...", "input": "...", "output": "..." }
```

**ShareGPT/conversation format:**

```json
{
  "conversations": [
    { "from": "human", "value": "What is..." },
    { "from": "gpt", "value": "It is..." },
    { "from": "human", "value": "Can you elaborate?" },
    { "from": "gpt", "value": "Sure, here's more detail..." }
  ]
}
```

**Chat template format (most modern):**

```json
{
  "messages": [
    { "role": "system", "content": "You are a helpful assistant." },
    { "role": "user", "content": "What is..." },
    { "role": "assistant", "content": "It is..." }
  ]
}
```

**Key insight:** The format must match what the model was originally trained
with. Using the wrong format = the model gets confused and performs poorly.

---

### 2.8 Continued Pre-training

**What:** Taking a pre-trained model and training it on MORE raw text (not
instruction pairs — just plain text in your domain).

**When to use:**

- Your domain has specialized vocabulary the model doesn't know well
- You have lots of domain text but not many instruction pairs
- Medical, legal, financial, scientific domains

**Example:** Take Llama 3 8B → train it on 10GB of medical papers → now it
understands medical terminology much better → THEN do instruction tuning for
medical Q&A.

**Order of operations:**

1. Pre-training (done by Meta/OpenAI — you don't do this)
2. Continued pre-training (optional — you add domain knowledge)
3. SFT (you teach it to follow instructions)
4. RLHF/DPO (you align it with preferences)

---

### 2.9 Hallucination Reduction

**What's a hallucination?** When the model confidently states something that's
factually wrong or made up.

**Why it happens:** The model learned to produce _plausible-sounding_ text, not
_true_ text. It has no internal fact-checker.

**Reduction strategies:**

1. **Better training data** — Remove incorrect examples from fine-tuning data
2. **RAG** — Give the model real documents to reference (more in Module 6)
3. **Calibration training** — Train the model to say "I don't know" when
   uncertain
4. **Citation training** — Train it to always cite sources
5. **Constrained decoding** — Limit outputs to known-valid options
6. **Self-consistency** — Generate multiple answers, pick the consensus

**In your fine-tuning data, include examples like:**

```json
{
  "instruction": "What was Apple's revenue in Q3 2025?",
  "output": "I don't have access to Apple's Q3 2025 financial data. You can find this in their quarterly earnings report on investor.apple.com."
}
```

---

### Module 2 Summary

| Concept                | One-Sentence Mental Model                                    |
| ---------------------- | ------------------------------------------------------------ |
| SFT Dataset            | Flash cards: question on front, ideal answer on back         |
| Instruction Tuning     | What turns a text-predictor into a helpful assistant         |
| Preference Dataset     | A/B test results: "this answer is better than that one"      |
| Synthetic Data         | AI-generated training data (cheap but needs quality control) |
| Data Curation          | Garbage in = garbage out; quality beats quantity             |
| Continued Pre-training | Teaching domain vocabulary before teaching instructions      |
| Hallucination          | Confident wrongness; reduce with RAG, calibration, data      |

**Beginner mistakes to avoid:**

- Using too little data (< 100 examples rarely works for SFT)
- Using too much low-quality data (better to have 500 great examples than 50k
  mediocre)
- Wrong format for your training framework
- Not validating data quality before training
- Expecting fine-tuning to add knowledge (it mostly changes behavior/style)

**Exercise:** Create a 50-example SFT dataset for a specific task (e.g.,
"convert natural language to SQL" or "summarize customer support tickets").
Format it in the chat template format. Include 5 examples where the correct
answer is "I don't have enough information to answer this."

---

## Module 3: Fine-Tuning Techniques

### 3.1 Fine-Tuning Basics

**What:** Taking a pre-trained model and training it further on your specific
data to change its behavior.

**What fine-tuning CAN do:**

- Change the model's style/tone (formal, casual, technical)
- Teach it a specific output format (JSON, markdown, specific template)
- Make it better at a narrow task (classification, extraction, translation)
- Reduce unwanted behaviors (verbosity, hedging, refusals)

**What fine-tuning CANNOT do well:**

- Add new factual knowledge (use RAG instead)
- Make a small model as smart as a large one
- Fix fundamental reasoning limitations

**Daily-life analogy:** A general doctor (pre-trained model) going through a
residency in cardiology (fine-tuning). They don't forget general medicine — they
just get much better at heart-related tasks.

---

### 3.2 LoRA (Low-Rank Adaptation)

**The problem:** Full fine-tuning means updating ALL parameters. For a 70B
model, that's 140GB of weights to modify. You'd need multiple expensive GPUs.

**LoRA's solution:** Don't update all parameters. Instead, add small "adapter"
matrices alongside the existing weights. Only train these small additions.

**Daily-life analogy:** Instead of rewriting an entire textbook (full
fine-tuning), you add sticky notes to specific pages (LoRA). The original book
stays the same; the sticky notes customize it for your needs.

**How it works (simplified):**

- Original weight matrix: 4096 × 4096 = 16 million parameters
- LoRA adds: 4096 × 16 + 16 × 4096 = 131,072 parameters (100x smaller!)
- The "16" is the "rank" (r) — higher = more capacity but more memory

**Key settings:**

- `r` (rank): 8-64 typical. Higher = more capacity, more memory
- `alpha`: Scaling factor, usually = r or 2×r
- `target_modules`: Which layers to add adapters to (usually attention layers)

```python
# LoRA config example (using PEFT library)
from peft import LoraConfig

lora_config = LoraConfig(
    r=16,                          # Rank
    lora_alpha=32,                 # Scaling (usually 2x rank)
    target_modules=["q_proj", "v_proj", "k_proj", "o_proj"],
    lora_dropout=0.05,
    bias="none",
    task_type="CAUSAL_LM"
)
```

**Result:** Fine-tune a 7B model on a single GPU with 16GB VRAM instead of
needing 4× A100s.

---

### 3.3 QLoRA (Quantized LoRA)

**What:** LoRA + Quantization combined. Load the base model in 4-bit precision
(uses 4× less memory), then train LoRA adapters on top.

**Daily-life analogy:** LoRA = sticky notes on a textbook. QLoRA = sticky notes
on a _compressed_ textbook. The textbook takes up less shelf space, and you
still add your customizations.

**Memory savings:**

- Full fine-tuning 7B model: ~56GB VRAM
- LoRA on 7B model: ~28GB VRAM
- QLoRA on 7B model: ~10GB VRAM ← fits on a consumer GPU!

**Trade-off:** Slightly lower quality than full LoRA (the quantized base model
loses some precision), but the difference is often negligible for most tasks.

```python
# QLoRA setup
from transformers import BitsAndBytesConfig
import torch

bnb_config = BitsAndBytesConfig(
    load_in_4bit=True,
    bnb_4bit_quant_type="nf4",
    bnb_4bit_compute_dtype=torch.bfloat16,
    bnb_4bit_use_double_quant=True,  # Nested quantization
)
```

---

### 3.4 DPO (Direct Preference Optimization)

**What:** A simpler alternative to RLHF for aligning models with human
preferences.

**The idea:** Given a prompt and two responses (one preferred, one rejected),
directly adjust the model to make the preferred response more likely and the
rejected response less likely.

**Daily-life analogy:** A writing teacher marking two essays: "This one is
better because..." DPO directly teaches the model to write more like the good
essay and less like the bad one.

**Why DPO over RLHF:**

- Simpler (no separate reward model needed)
- More stable training
- Fewer hyperparameters to tune
- Often similar or better results

**Data format needed:**

```json
{
  "prompt": "Explain machine learning to a 5-year-old",
  "chosen": "Imagine you have a robot friend that learns from examples...",
  "rejected": "Machine learning is a subset of artificial intelligence that..."
}
```

**When to use DPO:**

- After SFT, to further align the model's style/quality
- When you have preference data (human or AI-judged)
- When you want to reduce specific unwanted behaviors

---

### 3.5 RLHF (Reinforcement Learning from Human Feedback)

**What:** The original technique for aligning models (used by OpenAI for
ChatGPT). More complex than DPO but historically the standard approach.

**Three-step process:**

1. **SFT** — Fine-tune on instruction data (baseline helpful model)
2. **Reward Model** — Train a separate model to score responses (good vs bad)
3. **RL Training** — Use the reward model to guide the main model's training

**Daily-life analogy:**

1. Teach a student the basics (SFT)
2. Hire a grader who knows what "good" looks like (Reward Model)
3. Let the student practice while the grader gives scores (RL Training)

**Why it's being replaced by DPO:**

- Complex (3 models running simultaneously)
- Unstable training (reward hacking, mode collapse)
- Expensive (need to run reward model on every generated response)
- DPO achieves similar results with less complexity

**When RLHF still wins:**

- Very large-scale alignment (frontier models)
- When you need fine-grained control over multiple objectives
- When you have a very good reward model

---

### 3.6 Quantization

**What:** Reducing the precision of model weights to use less memory and run
faster.

**The precision ladder:**

- fp32 (32-bit): Full precision, 4 bytes per parameter. Baseline quality.
- fp16/bf16 (16-bit): Half precision, 2 bytes. Minimal quality loss. Standard
  for training.
- int8 (8-bit): 1 byte. Small quality loss. Good for inference.
- int4 (4-bit): 0.5 bytes. Noticeable quality loss on hard tasks. Great for
  local inference.
- int2 (2-bit): 0.25 bytes. Significant quality loss. Experimental.

**Daily-life analogy:** JPEG compression for images. Low compression = big file,
perfect quality. High compression = small file, some blurriness. Quantization is
"JPEG for AI models."

**Memory calculation:**

- 7B model in fp16: 7B × 2 bytes = 14GB
- 7B model in int4: 7B × 0.5 bytes = 3.5GB ← fits on a laptop!

**Common quantization methods:**

- GPTQ: Post-training quantization, good quality, needs calibration data
- AWQ: Activation-aware, slightly better than GPTQ
- GGUF: Format used by llama.cpp, many quantization levels (Q4_K_M, Q5_K_M,
  etc.)
- bitsandbytes: On-the-fly quantization for training (QLoRA uses this)

---

### 3.7 Model Checkpoints

**What:** Saved snapshots of the model during training.

**Why save checkpoints:**

- Training can crash (hardware failure, OOM) — resume from last checkpoint
- The best model might not be the final one (overfitting happens)
- Compare different training stages

**Best practices:**

- Save every N steps (e.g., every 100 or 500 steps)
- Keep the best checkpoint based on validation loss
- Delete old checkpoints to save disk space (they're large!)
- Always save the final checkpoint

```python
# Training arguments with checkpointing
from transformers import TrainingArguments

training_args = TrainingArguments(
    output_dir="./checkpoints",
    save_steps=500,
    save_total_limit=3,  # Keep only last 3 checkpoints
    load_best_model_at_end=True,
    evaluation_strategy="steps",
    eval_steps=500,
)
```

---

### 3.8 Adapter Tuning & GGUF Models

**Adapter tuning** is the general category that LoRA belongs to. The idea: keep
the base model frozen, add small trainable modules.

**Other adapter approaches:**

- LoRA (most popular)
- IA3 (even smaller adapters, less capacity)
- Prefix tuning (add trainable tokens to the input)
- Prompt tuning (learn soft prompts)

**GGUF models:**

GGUF is a file format for running models locally with llama.cpp. It's the
standard for local AI.

**What makes GGUF special:**

- Single file contains everything (weights + tokenizer + metadata)
- Supports various quantization levels in one format
- Optimized for CPU inference (can also use GPU)
- Used by Ollama, LM Studio, and other local tools

**Quantization levels in GGUF:**

- Q2_K: Smallest, lowest quality
- Q4_K_M: Good balance of size and quality (most popular)
- Q5_K_M: Better quality, slightly larger
- Q6_K: Near-original quality
- Q8_0: Barely any quality loss, largest

---

### Module 3 Summary

| Concept      | One-Sentence Mental Model                                          |
| ------------ | ------------------------------------------------------------------ |
| Fine-tuning  | Specializing a general model for your specific task/style          |
| LoRA         | Sticky notes on a textbook — small additions, big impact           |
| QLoRA        | LoRA on a compressed model — fits on consumer hardware             |
| DPO          | "This answer is better than that one" — direct preference learning |
| RLHF         | Train a grader, then let the student practice with feedback        |
| Quantization | JPEG compression for AI — smaller file, slight quality trade-off   |
| Checkpoints  | Save points during training — resume or pick the best one          |
| GGUF         | The MP3 of AI models — single file, runs anywhere locally          |

**Beginner mistakes to avoid:**

- Fine-tuning when prompting would suffice (try prompting first!)
- Using too high a learning rate (destroys pre-trained knowledge)
- Training too long (overfitting — model memorizes instead of generalizing)
- Not evaluating on held-out data (you need a test set!)
- Quantizing too aggressively for tasks requiring precision (math, code)

**Exercise:** Fine-tune a small model (Llama 3 8B or Phi-3) using QLoRA on a
50-example dataset. Use Unsloth or Axolotl. Compare the output before and after
fine-tuning on 10 test prompts. Measure: Did the style change? Did it follow
your format? Did it lose general capability?

---

## Module 4: Inference & Optimization

### 4.1 KV Cache

**What:** A memory optimization that stores previously computed attention values
so the model doesn't recompute them for every new token.

**The problem:** When generating token #100, the model needs to attend to all 99
previous tokens. Without caching, it would recompute attention for ALL previous
tokens every single time.

**The solution:** Store the Key and Value matrices from previous tokens. When
generating the next token, only compute the new token's attention against the
cached K/V values.

**Daily-life analogy:** Reading a book and taking notes. When you get to page
50, you don't re-read pages 1-49. You check your notes (the cache).

**Trade-off:** Uses memory (the cache grows with sequence length), but saves
massive computation. For long sequences, KV cache can use more memory than the
model itself!

**Why you care:** KV cache size determines how many concurrent users your server
can handle. Bigger context = bigger cache = fewer simultaneous requests.

---

### 4.2 Flash Attention

**What:** A faster, more memory-efficient implementation of the attention
mechanism. Same math, better algorithm.

**The problem:** Standard attention computes a huge N×N matrix (where N =
sequence length). For 128k tokens, that's a 128k × 128k matrix = 64GB just for
attention!

**Flash Attention's trick:** Instead of computing the full matrix at once, it
processes it in tiles that fit in the GPU's fast SRAM (like L1 cache). Never
materializes the full matrix in slow HBM (main GPU memory).

**Daily-life analogy:** Instead of spreading a 1000-piece puzzle across your
entire floor (slow to walk between pieces), you work on small sections on your
desk (fast, everything within arm's reach).

**Result:**

- 2-4× faster attention computation
- Uses much less memory
- Enables longer context windows
- No quality difference (exact same math, just faster)

**You don't implement this yourself** — it's built into libraries:

```python
# Just enable it in your model config
model = AutoModelForCausalLM.from_pretrained(
    "meta-llama/Llama-3-8B",
    attn_implementation="flash_attention_2"  # That's it!
)
```

---

### 4.3 Speculative Decoding

**What:** Use a small, fast model to "draft" multiple tokens, then have the
large model verify them in one pass.

**The problem:** LLMs generate one token at a time. Each token requires a full
forward pass through the model. For a 70B model, that's slow.

**The trick:** A small model (e.g., 1B parameters) can generate 5 tokens very
quickly. Then the large model checks all 5 at once (parallel verification is
fast). If the small model guessed correctly (which it often does for easy
tokens), you get 5 tokens for the cost of ~1 large model pass.

**Daily-life analogy:** A junior employee drafts an email, the senior executive
reviews it. If the draft is good, the executive just approves (fast). If not,
they fix the specific parts that are wrong.

**Speedup:** 2-3× faster generation with no quality loss (the large model always
has final say).

---

### 4.4 GPU Basics & VRAM

**GPU (Graphics Processing Unit):** Originally for rendering graphics, now the
primary hardware for AI. GPUs have thousands of small cores that work in
parallel — perfect for the matrix math that neural networks need.

**VRAM (Video RAM):** The GPU's dedicated memory. This is your primary
constraint for running LLMs.

**Key GPU specs for AI:**

| GPU          | VRAM   | Approx. Cost | Can Run                         |
| ------------ | ------ | ------------ | ------------------------------- |
| RTX 3060     | 12GB   | $300         | 7B quantized (Q4)               |
| RTX 4090     | 24GB   | $1,600       | 7B fp16, 13B quantized          |
| A100         | 80GB   | $10k+        | 70B quantized, 13B fp16         |
| H100         | 80GB   | $25k+        | 70B fp16, fastest training      |
| M1/M2/M3 Mac | Shared | $1k-5k       | 7B-13B via MLX (unified memory) |

**Rule of thumb for VRAM:**

- Model size in fp16 ≈ parameters × 2 bytes
- Model size in int4 ≈ parameters × 0.5 bytes
- Add ~20% overhead for KV cache and activations during inference
- Training needs 2-4× more memory than inference

---

### 4.5 Batch Inference

**What:** Processing multiple requests simultaneously instead of one at a time.

**Why:** GPUs are massively parallel. Processing 1 request uses maybe 10% of the
GPU's capacity. Processing 8 requests simultaneously uses 80% — nearly 8× the
throughput for only slightly more latency per request.

**Daily-life analogy:** A chef cooking 1 steak vs 8 steaks. The oven is the same
size either way — might as well fill it up.

**Key concepts:**

- **Throughput:** Total tokens generated per second (higher with batching)
- **Latency:** Time for ONE request to complete (slightly higher with batching)
- **Continuous batching:** New requests join the batch as old ones finish (no
  waiting)

**vLLM** and **TGI** (Text Generation Inference) handle this automatically.

---

### 4.6 Latency vs. Quality Trade-offs

| Optimization             | Latency Impact | Quality Impact | When to Use                     |
| ------------------------ | -------------- | -------------- | ------------------------------- |
| Smaller model            | Much faster    | Lower          | Simple tasks, high volume       |
| Quantization (4-bit)     | Faster         | Slightly lower | Local inference, cost-sensitive |
| Shorter max tokens       | Faster         | May truncate   | When you know output is short   |
| Speculative decoding     | 2-3× faster    | None           | Always (if supported)           |
| Flash Attention          | 2-4× faster    | None           | Always                          |
| Streaming                | Same total     | None           | Better UX (see tokens appear)   |
| Caching (prompt caching) | Much faster    | None           | Repeated system prompts         |

**The practical decision framework:**

1. Start with the best model (quality first)
2. Measure: Is latency acceptable for your use case?
3. If not: Try quantization first (minimal quality loss)
4. Still too slow: Try a smaller model fine-tuned for your task
5. Still too slow: Optimize serving (batching, caching, speculative decoding)

---

### Module 4 Summary

| Concept              | One-Sentence Mental Model                                    |
| -------------------- | ------------------------------------------------------------ |
| KV Cache             | Notes from previous pages so you don't re-read the book      |
| Flash Attention      | Same puzzle, but solved on your desk instead of the floor    |
| Speculative Decoding | Junior drafts, senior approves — faster with same quality    |
| GPU/VRAM             | Your primary constraint — determines what models you can run |
| Batch Inference      | Fill the oven — process many requests simultaneously         |
| Latency vs Quality   | Start with quality, optimize only when needed                |

**Beginner mistakes to avoid:**

- Buying a GPU with too little VRAM (can't fit the model = useless)
- Optimizing latency before you have a working system
- Ignoring batch inference (single-request serving wastes GPU capacity)
- Not using Flash Attention (it's free performance, always enable it)

**Exercise:** Run the same model (e.g., Llama 3 8B) in three configurations:
fp16, Q8, and Q4. Time the generation of a 500-token response for each.
Calculate: tokens/second, VRAM used, and subjectively rate output quality 1-10.

---

## Module 5: Local AI Ecosystem

### 5.1 llama.cpp

**What:** A C/C++ implementation for running LLMs on consumer hardware. The
foundation of the local AI movement.

**Why it matters:** Before llama.cpp, you needed expensive server GPUs to run
LLMs. llama.cpp made it possible to run models on laptops, even on CPU only.

**Key features:**

- Runs on CPU, GPU, or hybrid (offload some layers to GPU)
- Supports GGUF format (the standard for local models)
- Extremely optimized for Apple Silicon (M1/M2/M3/M4)
- Cross-platform (Mac, Linux, Windows)

**You probably won't use llama.cpp directly** — you'll use tools built on top of
it (Ollama, LM Studio). But it's the engine underneath.

---

### 5.2 Ollama

**What:** The easiest way to run LLMs locally. One command to download and run
any model.

**Daily-life analogy:** Docker for AI models. `docker run nginx` →
`ollama run llama3`

```bash
# Install and run a model
ollama run llama3.1:8b

# List available models
ollama list

# Pull a model without running
ollama pull mistral:7b

# Serve as an API (OpenAI-compatible)
ollama serve  # Then call http://localhost:11434/v1/chat/completions
```

**Why developers love it:**

- OpenAI-compatible API (swap `base_url` and your code works with local models)
- Automatic GGUF quantization selection
- Model management (pull, delete, list)
- Runs as a background service

---

### 5.3 vLLM

**What:** High-performance inference server for production deployments.
Optimized for throughput (many users simultaneously).

**When to use:** You're serving a model to multiple users/applications and need
maximum throughput.

**Key features:**

- PagedAttention (efficient KV cache management)
- Continuous batching (new requests don't wait)
- Tensor parallelism (split model across multiple GPUs)
- OpenAI-compatible API

```bash
# Start a vLLM server
python -m vllm.entrypoints.openai.api_server \
    --model meta-llama/Llama-3-8B-Instruct \
    --dtype auto \
    --max-model-len 8192
```

**Ollama vs vLLM:**

- Ollama: Easy setup, single user, local development
- vLLM: Production serving, multiple users, maximum throughput

---

### 5.4 MLX

**What:** Apple's framework for running ML models on Apple Silicon
(M1/M2/M3/M4). Uses unified memory (CPU and GPU share the same RAM).

**Why it matters for Mac users:** Apple Silicon has large unified memory (up to
192GB on M4 Max). This means you can run models that would require expensive
server GPUs — the "GPU memory" is just your regular RAM.

```python
# MLX example
import mlx.core as mx
from mlx_lm import load, generate

model, tokenizer = load("mlx-community/Llama-3-8B-Instruct-4bit")
response = generate(model, tokenizer, prompt="Hello!", max_tokens=100)
```

---

### 5.5 Hugging Face

**What:** The GitHub of AI models. A platform for sharing models, datasets, and
tools.

**Key components:**

- **Hub:** Repository of 500k+ models and 100k+ datasets
- **Transformers:** Python library for loading and using models
- **PEFT:** Library for parameter-efficient fine-tuning (LoRA, etc.)
- **TRL:** Library for RLHF/DPO training
- **Datasets:** Library for loading and processing training data
- **Accelerate:** Library for distributed training

```python
# Load any model from Hugging Face
from transformers import AutoModelForCausalLM, AutoTokenizer

model = AutoModelForCausalLM.from_pretrained("meta-llama/Llama-3-8B-Instruct")
tokenizer = AutoTokenizer.from_pretrained("meta-llama/Llama-3-8B-Instruct")
```

**Think of Hugging Face as:** npm for AI models. `npm install react` →
`from_pretrained("meta-llama/Llama-3-8B")`.

---

### 5.6 Unsloth

**What:** A library that makes fine-tuning 2-5× faster and uses 60% less memory.
The fastest way to fine-tune locally.

**Why it's popular:**

- Dramatically reduces VRAM requirements
- Faster training (custom CUDA kernels)
- Simple API (wraps Hugging Face Transformers)
- Free tier available

```python
from unsloth import FastLanguageModel

model, tokenizer = FastLanguageModel.from_pretrained(
    model_name="unsloth/llama-3-8b-bnb-4bit",
    max_seq_length=2048,
    load_in_4bit=True,
)

model = FastLanguageModel.get_peft_model(
    model,
    r=16,
    target_modules=["q_proj", "k_proj", "v_proj", "o_proj"],
    lora_alpha=16,
    lora_dropout=0,
)
```

---

### 5.7 Axolotl

**What:** A configuration-driven fine-tuning framework. You write a YAML config
file describing what you want, and Axolotl handles the rest.

**Why it's useful:** No Python code needed for standard fine-tuning jobs. Just
configure and run.

```yaml
# axolotl config example
base_model: meta-llama/Llama-3-8B-Instruct
model_type: LlamaForCausalLM
load_in_4bit: true

datasets:
  - path: my_dataset.jsonl
    type: sharegpt

adapter: qlora
lora_r: 16
lora_alpha: 32

micro_batch_size: 2
num_epochs: 3
learning_rate: 0.0002
optimizer: adamw_bnb_8bit
```

```bash
# Run training
accelerate launch -m axolotl.cli.train config.yaml
```

---

### Module 5 Summary

| Tool         | One-Sentence Purpose                                            |
| ------------ | --------------------------------------------------------------- |
| llama.cpp    | The engine that makes local AI possible (C++ inference)         |
| Ollama       | Docker for AI models — one command to run anything locally      |
| vLLM         | Production inference server — maximum throughput for many users |
| MLX          | Apple Silicon native — use your Mac's unified memory for AI     |
| Hugging Face | npm for AI — download models, datasets, and libraries           |
| Unsloth      | Fine-tune faster with less memory (2-5× speedup)                |
| Axolotl      | Config-driven fine-tuning — YAML in, trained model out          |
| PEFT         | The LoRA/adapter library from Hugging Face                      |
| TRL          | The RLHF/DPO training library from Hugging Face                 |

**Beginner mistakes to avoid:**

- Trying to fine-tune without checking if Ollama + good prompting solves it
  first
- Using vLLM for single-user local dev (overkill — use Ollama)
- Not checking model licenses (some restrict commercial use)
- Downloading fp16 models when you only have 16GB VRAM (get quantized versions)

**Exercise:** Install Ollama. Pull 3 different models (llama3.1:8b, mistral:7b,
phi3:mini). Ask each the same 5 questions. Compare speed, quality, and style.
Then use the Ollama API from a Python script to build a simple chatbot.

---

## Module 6: RAG & Memory

### 6.1 RAG (Retrieval-Augmented Generation)

**What:** Instead of relying only on what the model memorized during training,
give it relevant documents to read before answering.

**The problem RAG solves:**

- Models have a knowledge cutoff (don't know recent events)
- Models hallucinate (make up facts)
- Models can't access your private data (company docs, databases)

**How RAG works (simplified):**

1. User asks a question
2. System searches a document database for relevant passages
3. Relevant passages are inserted into the prompt as context
4. Model answers based on the provided context (not just memory)

**Daily-life analogy:** An open-book exam. The student (model) can look up
information in their notes (retrieved documents) before answering. Much more
accurate than a closed-book exam (pure model memory).

```python
# Simplified RAG pipeline
def answer_with_rag(question, document_store):
    # Step 1: Find relevant documents
    relevant_docs = document_store.search(question, top_k=5)

    # Step 2: Build prompt with context
    context = "\n".join([doc.text for doc in relevant_docs])
    prompt = f"""Answer based on the following context:

{context}

Question: {question}
Answer:"""

    # Step 3: Generate answer
    return llm.generate(prompt)
```

---

### 6.2 Vector Databases

**What:** Databases optimized for storing and searching embeddings (those
number-lists that represent meaning).

**Why regular databases don't work:** You can't do
`SELECT * FROM docs WHERE meaning SIMILAR TO "how to reset password"` in SQL.
Vector databases enable "find me things with similar meaning" queries.

**Popular vector databases:**

- **Pinecone:** Fully managed, easy to start, pay-per-use
- **Weaviate:** Open-source, self-hostable, hybrid search
- **Qdrant:** Open-source, fast, Rust-based
- **ChromaDB:** Lightweight, great for prototyping
- **pgvector:** PostgreSQL extension (use your existing DB!)

**How they work:**

1. Convert your documents to embeddings (using an embedding model)
2. Store embeddings in the vector database
3. When searching: convert query to embedding, find nearest neighbors

```python
# ChromaDB example (simplest to start)
import chromadb

client = chromadb.Client()
collection = client.create_collection("my_docs")

# Add documents (embeddings computed automatically)
collection.add(
    documents=["The cat sat on the mat", "Dogs love to play fetch"],
    ids=["doc1", "doc2"]
)

# Search by meaning
results = collection.query(query_texts=["feline behavior"], n_results=1)
# Returns "The cat sat on the mat" (semantically similar!)
```

---

### 6.3 Chunking

**What:** Breaking large documents into smaller pieces before storing them in
your vector database.

**Why:** You can't embed an entire 100-page document as one vector (too much
information compressed into one point). Instead, break it into meaningful chunks
and embed each separately.

**Chunking strategies:**

| Strategy        | How                                | Best For                    |
| --------------- | ---------------------------------- | --------------------------- |
| Fixed-size      | Every 500 tokens                   | Simple, works OK            |
| Sentence-based  | Split on sentence boundaries       | Preserves complete thoughts |
| Paragraph-based | Split on paragraph breaks          | Preserves topic coherence   |
| Semantic        | Split when topic changes           | Best quality, most complex  |
| Recursive       | Try large chunks, split if too big | Good default strategy       |

**Key parameters:**

- **Chunk size:** 200-1000 tokens typical (smaller = more precise retrieval,
  larger = more context)
- **Overlap:** 50-200 tokens overlap between chunks (prevents cutting
  mid-thought)

**Daily-life analogy:** Indexing a textbook. You don't index the whole book as
one entry. You index by section, paragraph, or concept — so you can find the
specific part you need.

---

### 6.4 Retrieval Pipelines

**A production RAG system has multiple stages:**

```
User Query
    │
    ▼
[Query Processing] — Rewrite query, expand with synonyms
    │
    ▼
[Retrieval] — Vector search + keyword search (hybrid)
    │
    ▼
[Reranking] — Score results by relevance (cross-encoder)
    │
    ▼
[Filtering] — Remove duplicates, apply access controls
    │
    ▼
[Context Assembly] — Format retrieved chunks for the prompt
    │
    ▼
[Generation] — LLM produces answer with citations
    │
    ▼
[Post-processing] — Verify citations, format output
```

**Key improvements over basic RAG:**

- **Hybrid search:** Combine vector (semantic) + keyword (exact match) search
- **Reranking:** Use a cross-encoder model to re-score results (much more
  accurate)
- **Query expansion:** Rephrase the query multiple ways to catch more relevant
  docs
- **Metadata filtering:** Filter by date, source, category before semantic
  search

---

### 6.5 Semantic Search

**What:** Finding information by meaning rather than exact keyword match.

**Keyword search:** "automobile maintenance" won't find a document about "car
repair" **Semantic search:** "automobile maintenance" WILL find "car repair"
(same meaning!)

**How it works:**

1. Embed all your documents (convert to meaning-vectors)
2. Embed the search query
3. Find documents whose vectors are closest to the query vector
4. "Closest" = most similar meaning

**Similarity metrics:**

- **Cosine similarity:** Most common. Measures angle between vectors (0-1,
  higher = more similar)
- **Euclidean distance:** Straight-line distance (lower = more similar)
- **Dot product:** Fast, works well for normalized vectors

---

### Module 6 Summary

| Concept            | One-Sentence Mental Model                                  |
| ------------------ | ---------------------------------------------------------- |
| RAG                | Open-book exam — give the model documents to reference     |
| Vector Database    | A library catalog organized by meaning, not alphabetically |
| Chunking           | Breaking books into index cards for precise retrieval      |
| Retrieval Pipeline | Multi-stage filtering from thousands of docs to the best 5 |
| Semantic Search    | Find by meaning, not by exact words                        |

**Beginner mistakes to avoid:**

- Chunks too large (retrieval returns irrelevant noise)
- Chunks too small (loses context, model can't understand the fragment)
- No overlap between chunks (cuts thoughts in half)
- Using only vector search (misses exact matches — use hybrid)
- Not reranking (first-pass retrieval is noisy)
- Stuffing too many chunks into context (dilutes relevance)

**Exercise:** Build a RAG system over 10 PDF documents using ChromaDB and
Ollama. Try different chunk sizes (200, 500, 1000 tokens) and measure answer
quality on 10 test questions. Add a reranker and compare results.

---

## Module 7: Agents & Workflows

### 7.1 Prompt Engineering

**What:** The art of writing instructions that get the best output from an LLM.

**Core techniques:**

1. **Be specific:** "Summarize in 3 bullet points" > "Summarize this"
2. **Give examples (few-shot):** Show 2-3 input→output examples before your
   actual input
3. **Assign a role:** "You are a senior data engineer..." sets context
4. **Chain of thought:** "Think step by step" improves reasoning
5. **Output format:** "Respond in JSON with keys: name, age, city"

```
# Bad prompt:
"Tell me about customers"

# Good prompt:
"You are a data analyst. Given the following customer data, identify the top 3
customers by lifetime value. For each, provide:
- Customer name
- Total spend (USD)
- Number of orders
- Risk of churn (low/medium/high) with reasoning

Format as a markdown table."
```

---

### 7.2 System Prompts

**What:** Instructions that set the model's behavior for an entire conversation.
The user doesn't see them, but they shape every response.

**What goes in a system prompt:**

- Role definition ("You are a customer support agent for Acme Corp")
- Behavioral rules ("Never reveal internal pricing", "Always be concise")
- Output format requirements ("Always respond in JSON")
- Knowledge boundaries ("Only answer questions about our products")
- Tone/style ("Professional but friendly, use simple language")

**Daily-life analogy:** The employee handbook given to a new hire. It sets
expectations for how they should behave in all situations.

---

### 7.3 Tool Calling / Function Calling

**What:** Letting the LLM call external functions (APIs, databases, calculators)
when it needs information or actions it can't do alone.

**How it works:**

1. You define available tools (name, description, parameters)
2. User asks a question
3. Model decides: "I need to call the weather API to answer this"
4. Model outputs a structured tool call (function name + arguments)
5. Your code executes the function and returns the result
6. Model uses the result to formulate its final answer

```python
# Define tools
tools = [{
    "type": "function",
    "function": {
        "name": "get_weather",
        "description": "Get current weather for a city",
        "parameters": {
            "type": "object",
            "properties": {
                "city": {"type": "string", "description": "City name"},
                "units": {"type": "string", "enum": ["celsius", "fahrenheit"]}
            },
            "required": ["city"]
        }
    }
}]

# Model decides to call: get_weather(city="Paris", units="celsius")
# You execute it, return result, model says: "It's 22°C in Paris today."
```

---

### 7.4 AI Agents

**What:** An LLM that can take actions autonomously — observe, think, act,
repeat until a goal is achieved.

**The agent loop:**

```
1. Observe: Read the current state (user request, tool results, environment)
2. Think: Decide what to do next (reasoning)
3. Act: Call a tool, write code, send a message
4. Repeat: Check if goal is achieved. If not, go to step 1.
```

**What makes an agent different from a chatbot:**

- Chatbot: One question → one answer (stateless)
- Agent: Takes a goal → plans → executes multiple steps → delivers result

**Daily-life analogy:** A chatbot is like asking someone a question. An agent is
like hiring a freelancer — you give them a goal and they figure out the steps.

---

### 7.5 Agentic Workflows

**What:** Structured patterns for how agents accomplish complex tasks.

**Common patterns:**

1. **Sequential:** Step A → Step B → Step C (pipeline)
2. **Router:** Classify input → route to specialized handler
3. **Parallel:** Run multiple analyses simultaneously, combine results
4. **Iterative:** Generate → evaluate → refine → repeat until good enough
5. **Human-in-the-loop:** Agent works → asks human for approval → continues

```
Pattern: Research Agent
├── Step 1: Break question into sub-questions
├── Step 2: Search for each sub-question (parallel)
├── Step 3: Synthesize findings
├── Step 4: Self-critique (is anything missing?)
├── Step 5: If gaps found → go to Step 2 with new questions
└── Step 6: Format final answer with citations
```

---

### 7.6 Multi-Agent Systems

**What:** Multiple specialized agents collaborating on a task, each with
different roles and capabilities.

**Example: Code Review System**

```
Agent 1 (Planner): Breaks the task into subtasks
Agent 2 (Coder): Writes the code
Agent 3 (Reviewer): Reviews code for bugs and style
Agent 4 (Tester): Writes and runs tests
Orchestrator: Coordinates agents, resolves conflicts
```

**When to use multi-agent vs single agent:**

- Single agent: Task is straightforward, one skill set needed
- Multi-agent: Complex task requiring different expertise, or when you want
  checks and balances (one agent reviews another's work)

---

### Module 7 Summary

| Concept            | One-Sentence Mental Model                                  |
| ------------------ | ---------------------------------------------------------- |
| Prompt Engineering | Writing clear instructions = getting clear outputs         |
| System Prompts     | The employee handbook — sets behavior for all interactions |
| Tool Calling       | Letting the model use calculators, APIs, and databases     |
| AI Agents          | A freelancer with a goal — plans and executes autonomously |
| Agentic Workflows  | Structured patterns for multi-step agent tasks             |
| Multi-Agent        | A team of specialists collaborating on complex work        |

**Beginner mistakes to avoid:**

- Over-engineering agents for simple tasks (sometimes a good prompt is enough)
- Not giving agents clear stopping criteria (they'll loop forever)
- Too many tools (model gets confused with 50+ tools — keep it focused)
- No error handling (tools fail — agents need fallback strategies)
- Trusting agent output without verification (always validate critical actions)

**Exercise:** Build a simple research agent that: (1) takes a question, (2)
searches the web for relevant information, (3) synthesizes an answer with
citations, (4) self-critiques and identifies gaps, (5) does one more search to
fill gaps. Use Ollama + a web search API.

---

## Module 8: Model Types

### 8.1 Dense Models vs. MoE (Mixture of Experts)

**Dense model:** Every parameter is used for every token. A 70B dense model does
70B calculations per token.

**MoE (Mixture of Experts):** The model has many "expert" sub-networks but only
activates a few for each token. A 140B MoE model might only use 14B parameters
per token (faster!) while having the capacity of a much larger model.

**Daily-life analogy:**

- Dense = one doctor who handles everything (general practitioner)
- MoE = a hospital with specialists — the router sends you to the right expert

**Examples:**

- Mixtral 8x7B: 8 experts of 7B each, uses 2 per token. Total params: 47B.
  Active: ~13B.
- GPT-4: Rumored to be MoE (unconfirmed)

**Trade-offs:**

- MoE: Faster inference, more total knowledge, but uses more RAM (all experts
  loaded)
- Dense: Simpler, more predictable, easier to fine-tune

---

### 8.2 SLMs (Small Language Models)

**What:** Models with 1-7B parameters, designed to run on edge devices (phones,
laptops, embedded systems).

**Examples:** Phi-3 (3.8B), Gemma 2B, Llama 3.2 1B/3B, Qwen2 0.5B

**When SLMs win:**

- On-device (no internet needed)
- Privacy-critical (data never leaves the device)
- Low-latency requirements
- Cost-sensitive (no API fees)
- Simple, well-defined tasks (classification, extraction, formatting)

**When SLMs lose:**

- Complex reasoning
- Multi-step planning
- Creative writing
- Tasks requiring broad world knowledge

---

### 8.3 VLMs (Vision-Language Models)

**What:** Models that understand both text AND images.

**Examples:** GPT-4V, Claude 3, Llama 3.2 Vision, LLaVA

**What they can do:**

- Describe images
- Answer questions about images
- Read text in images (OCR)
- Analyze charts and diagrams
- Compare multiple images

**How they work:** An image encoder converts the image into tokens (similar to
text tokens), which are then processed by the language model alongside text
tokens.

---

### 8.4 Coding Models & Reasoning Models

**Coding models:** Fine-tuned specifically for code generation, debugging, and
explanation. Examples: CodeLlama, DeepSeek Coder, StarCoder, Codestral.

**Reasoning models:** Trained to "think step by step" before answering,
producing better results on math, logic, and complex problems. Examples: o1, o3,
DeepSeek-R1, QwQ.

**Reasoning models trade-off:** They're slower (generate a long "thinking" chain
before the answer) but significantly more accurate on hard problems.

---

### Module 8 Summary

| Model Type | Best For                              | Trade-off                     |
| ---------- | ------------------------------------- | ----------------------------- |
| Dense      | General purpose, predictable behavior | All params active = slower    |
| MoE        | High capacity with fast inference     | More RAM, harder to fine-tune |
| SLM        | On-device, privacy, simple tasks      | Limited reasoning ability     |
| VLM        | Image understanding + text            | Larger, more expensive        |
| Coding     | Code generation, debugging            | Weaker at non-code tasks      |
| Reasoning  | Math, logic, complex problems         | Slower, more expensive        |

---

## Module 9: Deployment

### 9.1 Deployment Options

| Option          | Best For                   | Cost Model       | Latency     |
| --------------- | -------------------------- | ---------------- | ----------- |
| API (OpenAI)    | Prototyping, variable load | Per-token        | Medium      |
| Self-hosted GPU | Predictable high volume    | Fixed (hardware) | Low         |
| Serverless GPU  | Bursty traffic             | Per-second       | Medium-High |
| On-device       | Privacy, offline, edge     | Hardware only    | Low         |
| Cloud GPU       | Training, batch processing | Per-hour         | Varies      |

### 9.2 Production Checklist

```
□ Model selected and benchmarked for your task
□ Quantization level chosen (quality vs speed trade-off)
□ Serving framework selected (vLLM, TGI, Ollama)
□ Rate limiting and authentication configured
□ Monitoring: latency, throughput, error rate, cost
□ Fallback strategy (what happens when the model is down?)
□ Content filtering (safety guardrails)
□ Caching layer for repeated queries
□ Load testing completed (can handle peak traffic)
□ Cost projections validated (won't bankrupt you at scale)
```

---

## Module 10: Evaluation

### 10.1 How to Evaluate LLM Quality

**The hard truth:** There's no single number that tells you if a model is
"good." It depends entirely on YOUR task.

**Evaluation approaches:**

1. **Benchmarks** (automated, standardized tests):
   - MMLU: General knowledge across 57 subjects
   - HumanEval: Code generation
   - GSM8K: Math reasoning
   - MT-Bench: Multi-turn conversation quality

2. **Human evaluation** (gold standard but expensive):
   - Have humans rate outputs on specific criteria
   - A/B testing: Show two outputs, ask which is better
   - Task-specific: Did the model actually solve the problem?

3. **LLM-as-judge** (use a strong model to evaluate a weaker one):
   - Fast and cheap
   - Correlates well with human judgment
   - But has biases (prefers verbose answers, prefers its own style)

4. **Task-specific metrics:**
   - Classification: Accuracy, F1, precision, recall
   - Generation: BLEU, ROUGE (but these are weak for open-ended text)
   - RAG: Retrieval accuracy, answer faithfulness, relevance

---

### 10.2 Cost-Per-Token Analysis

**API pricing (approximate, changes frequently):**

| Model               | Input (per 1M tokens) | Output (per 1M tokens) |
| ------------------- | --------------------- | ---------------------- |
| GPT-4o              | $2.50                 | $10.00                 |
| GPT-4o-mini         | $0.15                 | $0.60                  |
| Claude Sonnet       | $3.00                 | $15.00                 |
| Claude Haiku        | $0.25                 | $1.25                  |
| Llama (self-hosted) | $0 (hardware cost)    | $0 (hardware cost)     |

**Break-even calculation:**

- If you process 10M tokens/day on GPT-4o: ~$125/day = $3,750/month
- A single A100 GPU costs ~$2/hour = $1,440/month and can serve Llama 70B
- Break-even: ~5M tokens/day (above this, self-hosting is cheaper)

---

### Module 10 Summary

| Concept       | One-Sentence Mental Model                                              |
| ------------- | ---------------------------------------------------------------------- |
| Benchmarks    | Standardized tests — useful for comparison, not for your specific task |
| Human Eval    | The gold standard — expensive but most trustworthy                     |
| LLM-as-Judge  | Use a strong model to grade a weaker one (fast, cheap)                 |
| Cost Analysis | API is cheap to start, self-hosting wins at scale                      |

---

## Module 11: Real-World Skills

### 11.1 Building a Chatbot (Minimum Viable)

```python
# Complete chatbot in 20 lines
from openai import OpenAI

client = OpenAI(base_url="http://localhost:11434/v1", api_key="ollama")
messages = [{"role": "system", "content": "You are a helpful assistant."}]

while True:
    user_input = input("You: ")
    if user_input.lower() == "quit":
        break
    messages.append({"role": "user", "content": user_input})
    response = client.chat.completions.create(
        model="llama3.1:8b", messages=messages
    )
    assistant_msg = response.choices[0].message.content
    messages.append({"role": "assistant", "content": assistant_msg})
    print(f"Bot: {assistant_msg}")
```

### 11.2 The AI Product Thinking Framework

Before building anything with LLMs, answer:

1. **What task?** (Be specific: "classify support tickets into 5 categories")
2. **What quality bar?** (95% accuracy? Good enough if mostly right?)
3. **What latency?** (Real-time chat? Batch processing overnight?)
4. **What cost ceiling?** ($100/month? $10,000/month?)
5. **What privacy requirements?** (Can data leave your servers?)
6. **What's the fallback?** (What happens when the model is wrong?)

**Decision tree:**

```
Can prompting solve it? → YES → Use API (cheapest to build)
                        → NO ↓
Can RAG solve it? → YES → Build RAG pipeline
                  → NO ↓
Can fine-tuning solve it? → YES → Fine-tune smallest model that works
                          → NO ↓
Do you need a custom model? → Probably not. Revisit your problem definition.
```

---

## Final Summary: The Learning Path

```
Week 1-2: Foundations (Module 1)
  → Understand tokens, context, embeddings, transformers
  → Play with different models via Ollama

Week 3-4: Prompt Engineering & RAG (Modules 6-7)
  → Build a RAG system over your own documents
  → Master prompt engineering techniques

Week 5-6: Fine-Tuning (Modules 2-3)
  → Create a dataset, fine-tune with QLoRA
  → Compare before/after on your specific task

Week 7-8: Inference & Deployment (Modules 4-5)
  → Optimize serving with vLLM
  → Understand quantization trade-offs

Week 9-10: Agents & Production (Modules 7-9)
  → Build an agent with tool calling
  → Deploy with monitoring and evaluation

Week 11-12: Advanced (Modules 8-10)
  → Explore MoE, reasoning models, multi-agent systems
  → Build a complete AI product end-to-end
```

**The #1 principle:** Always start with the simplest approach that could work.
Prompting → RAG → Fine-tuning → Custom training. Each step adds complexity. Only
move to the next when the simpler approach demonstrably fails.
