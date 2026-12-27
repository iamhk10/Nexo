import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../models/avatars.dart';
import 'avatar.dart';

/// Avatar grid plus a name field with a "surprise me" button.
class AvatarPicker extends StatelessWidget {
  const AvatarPicker({
    super.key,
    required this.selected,
    required this.name,
    required this.onSelected,
  });

  final int selected;
  final TextEditingController name;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Center(child: NexoAvatar(index: selected, size: 108)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 4, 4, 4),
            decoration: BoxDecoration(
              color: context.glass,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: context.glassBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: name,
                    maxLength: 40,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.ink,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Your name',
                      counterText: '',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Surprise me',
                  onPressed: () => name.text = randomNickname(selected),
                  icon: const Icon(
                    Icons.casino_rounded,
                    color: NexoColors.blue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < kAvatarNames.length; i++)
                GestureDetector(
                  onTap: () => onSelected(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        width: 3,
                        color: i == selected
                            ? NexoColors.blue
                            : Colors.transparent,
                      ),
                    ),
                    child: NexoAvatar(index: i, size: 54),
                  ),
                ),
            ],
          ),
        ],
      );
}
