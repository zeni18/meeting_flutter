import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// One input keeps paste, backspace and SMS autofill working across all slots.
class SmsDigits extends StatelessWidget {
  const SmsDigits({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.busy,
    required this.error,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final bool busy, error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: SizedBox(
      height: 55,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TextField(
            key: const Key('sms-code'),
            controller: controller,
            focusNode: focusNode,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            readOnly: busy,
            showCursor: false,
            enableSuggestions: false,
            autocorrect: false,
            expands: true,
            maxLines: null,
            style: const TextStyle(color: Colors.transparent),
            decoration: const InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
              semanticCounterText: '四位验证码',
            ),
            onChanged: onChanged,
            onTap: () => controller.selection = TextSelection.collapsed(
              offset: controller.text.length,
            ),
          ),
          IgnorePointer(
            child: ExcludeSemantics(
              child: ListenableBuilder(
                listenable: Listenable.merge([controller, focusNode]),
                builder: (context, _) {
                  final value = controller.text;
                  return Row(
                    children: [
                      for (int i = 0; i < 4; i++) ...[
                        if (i > 0) const SizedBox(width: 32),
                        Expanded(
                          child: Container(
                            key: ValueKey('digit-$i'),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: error
                                      ? const Color(0xffff8497)
                                      : focusNode.hasFocus && i == value.length
                                      ? const Color(0xff778099)
                                      : const Color(0xff3f4450),
                                ),
                              ),
                            ),
                            child: Text(
                              i < value.length ? value[i] : '',
                              style: const TextStyle(fontSize: 35, height: 1.1),
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
