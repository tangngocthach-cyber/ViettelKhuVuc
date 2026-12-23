import 'package:flutter/material.dart';

import 'vkv_robot.dart';

/// Giữ nhãn "Hỏi đáp" ngay dưới linh vật để người dùng nhận ra lối vào.
class AskMascot extends StatelessWidget {
  final VoidCallback onPressed;
  final bool animate;
  const AskMascot({super.key, required this.onPressed, this.animate = true});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Mở Hỏi đáp',
    button: true,
    child: Tooltip(
      message: 'Hỏi đáp',
      excludeFromSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(34),
          onTap: onPressed,
          child: SizedBox(
            width: 78,
            height: 80,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Container(
                  height: 65,
                  width: 65,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                    gradient: const LinearGradient(
                      colors: [Color(0xffff4663), Color(0xffbe002a)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x32a00022),
                        blurRadius: 17,
                        offset: Offset(0, 5),
                      ),
                      BoxShadow(
                        color: Color(0x240a192f),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: -4,
                  child: ExcludeSemantics(
                    child: VkvRobot(size: 68, animate: animate),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xff1a2843),
                      border: Border.all(color: Colors.white, width: 1.6),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x25041431),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const SizedBox(
                      width: 72,
                      height: 23,
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        child: ExcludeSemantics(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              'Hỏi đáp',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
