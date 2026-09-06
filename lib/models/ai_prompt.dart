class AiPrompt {
  final String prompt;

  AiPrompt({required this.prompt});

  factory AiPrompt.fromJson(Map<String, dynamic> json) => AiPrompt(
    prompt: json['prompt'] as String,
  );

  Map<String, dynamic> toJson() => {'prompt': prompt};
}
