import 'package:material_ui/material_ui.dart';

class RoomComposer extends StatefulWidget {
  const RoomComposer(this.emoji, {super.key});
  final bool emoji;
  @override
  State<RoomComposer> createState() => _RoomComposerState();
}

class _RoomComposerState extends State<RoomComposer> {
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void submit(String text) {
    if (text.trim().isNotEmpty) Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        12,
        12,
        MediaQuery.viewInsetsOf(context).bottom + 10,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('room-input'),
                  controller: input,
                  autofocus: !widget.emoji,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    hintText: '聊聊吧～',
                    counterText: '',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                  onSubmitted: submit,
                ),
              ),
              TextButton(
                onPressed: () => submit(input.text),
                child: const Text('发送'),
              ),
            ],
          ),
          if (widget.emoji)
            Wrap(
              children: [
                for (final face in [
                  '😀',
                  '🥰',
                  '😎',
                  '🥳',
                  '😂',
                  '🎉',
                  '🌹',
                  '❤️',
                  '👍',
                  '🎤',
                  '👏',
                  '🎶',
                ])
                  TextButton(
                    onPressed: () => submit(face),
                    child: Text(face, style: const TextStyle(fontSize: 23)),
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}
