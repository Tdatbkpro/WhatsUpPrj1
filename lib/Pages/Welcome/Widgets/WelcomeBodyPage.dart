import 'package:flutter/material.dart';
import 'package:whats_up/Animation/lottie_animation.dart';
import 'package:whats_up/Config/Images.dart';
import 'package:whats_up/Config/Strings.dart';
class Welcomebodypage extends StatelessWidget {
  const Welcomebodypage({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        LottieAnimation(size: Size(224, 224), type: "welcome"),
        Text("Now You Are", style: Theme.of(context).textTheme.headlineMedium),
        Text("CONNECTED", style: Theme.of(context).textTheme.headlineLarge),
        const SizedBox(height: 16),
        Text(
          WelcomeString.dicription,
          style: Theme.of(context).textTheme.labelSmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
