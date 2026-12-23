import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'festive_service.dart';

/// The festival's short film, repeating without sound in a small gold frame between the festival's own
/// pictures. Sits above
/// the auction cards on Home, with its own space below. Nothing at all when this festival has no film.
class FestiveVideo extends StatelessWidget {
  const FestiveVideo({super.key});

  @override
  Widget build(BuildContext context) => Obx(() {
    final theme = FestiveService.to.theme.value;
    // A still picture when the phone asks for less motion.
    final film = theme?.art(
      MediaQuery.of(context).disableAnimations ? 'video_still' : 'video',
    );
    if (theme == null || film == null) return const SizedBox.shrink();
    final ground = theme.art('film_ground');
    final left = theme.art('film_left'), right = theme.art('film_right');

    return Padding(
      padding: EdgeInsets.fromLTRB(8.w, 0, 8.w, 14.h),
      child: ExcludeSemantics(
        child: SizedBox(
          height: 140.w,
          child: Stack(
            children: [
              if (ground != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 26.w,
                  child: Image.asset(ground, fit: BoxFit.fill),
                ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                bottom: 10.w,
                child: Center(
                  child: Container(
                    foregroundDecoration: BoxDecoration(
                      border: Border.all(
                        color: const Color(0xFFE9B23C),
                        width: 2.5,
                      ),
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1D2A4A), // the film's night sky
                      borderRadius: BorderRadius.circular(14.r),
                    ),
                    child: AspectRatio(
                      aspectRatio: theme.filmAspect,
                      child: RepaintBoundary(
                        child: Image.asset(
                          film,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (left != null)
                Positioned(
                  left: 0,
                  bottom: 2.w,
                  width: 82.w,
                  child: Image.asset(left),
                ),
              if (right != null)
                Positioned(
                  right: 0,
                  bottom: 2.w,
                  width: 74.w,
                  child: Image.asset(right),
                ),
            ],
          ),
        ),
      ),
    );
  });
}
