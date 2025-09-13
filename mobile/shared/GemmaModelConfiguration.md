# Gemma-3-1B-IT Model Integration Guide

## Model Requirements

### For iOS (TensorFlow Lite)
```
Model File: gemma_3_1b_it_quantized.tflite
Size: ~1GB (INT8 quantized)
Location: iOS App Bundle (Resources folder)
Framework: TensorFlow Lite iOS 2.14.0+
Model: google/gemma-3-1b-it (instruction-tuned)
```

### For Android (TensorFlow Lite)
```
Model File: gemma_3_1b_it_quantized.tflite
Size: ~1GB (INT8 quantized)
Location: Android assets folder
Framework: TensorFlow Lite Android 2.14.0+
Model: google/gemma-3-1b-it (instruction-tuned)
```

## Model Sources & Conversion

### Option 1: Official Google Gemma Repository
```bash
# Clone the official Gemma repository
git clone https://github.com/google-deepmind/gemma.git

# Convert to TensorFlow Lite format
python convert_to_tflite.py \
  --model_path=gemma-2b-it \
  --output_path=gemma_2_4b_quantized.tflite \
  --quantization=INT8
```

### Option 2: Hugging Face Transformers
```bash
# Using Hugging Face model
from transformers import AutoTokenizer, AutoModelForCausalLM
import tensorflow as tf

model_name = "google/gemma-2b-it"
model = AutoModelForCausalLM.from_pretrained(model_name)
tokenizer = AutoTokenizer.from_pretrained(model_name)

# Convert and quantize
converter = tf.lite.TFLiteConverter.from_saved_model(model_path)
converter.optimizations = [tf.lite.Optimize.DEFAULT]
converter.target_spec.supported_types = [tf.int8]

tflite_model = converter.convert()
```

### Option 3: Pre-converted Models (Recommended)
- MediaPipe Gemma models: https://ai.google.dev/edge/mediapipe/solutions/genai
- TensorFlow Hub: https://tfhub.dev/google/collections/gemma/1

## Integration Steps

### iOS Integration
1. Download `gemma_2_4b_quantized.tflite` (~2GB)
2. Add to Xcode project bundle
3. Update `LocalModelTensorFlowService.swift` with real tokenizer
4. Install SentencePiece for proper tokenization:
   ```swift
   import SentencePiece
   ```

### Android Integration
1. Place model in `src/main/assets/`
2. Update `TensorFlowLiteModelService.kt`
3. Add SentencePiece dependency:
   ```gradle
   implementation 'com.google.ai.edge.litert:litert-support:1.0.1'
   ```

## Tokenization Requirements

Both platforms need proper SentencePiece tokenization:

### iOS (Swift)
```swift
import SentencePiece

class GemmaTokenizer {
    private let processor: SentencePieceProcessor

    init(modelPath: String) {
        processor = SentencePieceProcessor(modelPath: modelPath)
    }

    func encode(_ text: String) -> [Int32] {
        return processor.encode(text)
    }

    func decode(_ tokens: [Int32]) -> String {
        return processor.decode(tokens)
    }
}
```

### Android (Kotlin)
```kotlin
import com.google.ai.edge.litert.support.text.SentencePieceTokenizer

class GemmaTokenizer(context: Context) {
    private val tokenizer = SentencePieceTokenizer.create(
        context.assets.open("tokenizer.model")
    )

    fun encode(text: String): IntArray {
        return tokenizer.encode(text)
    }

    fun decode(tokens: IntArray): String {
        return tokenizer.decode(tokens)
    }
}
```

## Alternative: MediaPipe GenAI (Recommended)

For easier integration, consider using MediaPipe GenAI which handles the model loading and tokenization:

### iOS
```swift
import MediaPipeGenAI

let model = LLMInference(modelPath: "gemma_2_4b_quantized.tflite")
let response = try await model.generateResponse(inputText: prompt)
```

### Android
```kotlin
import com.google.mediapipe.tasks.genai.llminference.LlmInference

val llmInference = LlmInference.createFromFile(context, "gemma_2_4b_quantized.tflite")
val response = llmInference.generateResponse(inputText)
```

## Model Download Strategy

Since 2GB is large for app bundles:

1. **On-Demand Download**: Download on first use
2. **Background Download**: Download during app idle time
3. **WiFi-Only**: Only download on WiFi to save user data
4. **Progressive**: Start with smaller model, upgrade to full model

Would you like me to:
1. Continue with the current mock implementation
2. Set up the actual Gemma model integration
3. Implement the on-demand download system

The current code structure will work with any of these approaches!