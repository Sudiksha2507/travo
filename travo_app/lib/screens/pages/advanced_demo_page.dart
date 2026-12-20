import 'package:material_ui/material_ui.dart';

import '../../state/travo_controller.dart';
import '../../widgets/weights_panel.dart';

class AdvancedDemoPage extends StatelessWidget {
  final TravoController controller;

  const AdvancedDemoPage({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Advanced (demo)')),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Matching Weights & Route Width',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tune how Travo ranks drivers and how far off-route a pickup can be. Changes re-rank your current search live.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  WeightsPanel(
                    weights: controller.weights,
                    corridorKm: controller.corridorKm,
                    expanded: true,
                    onToggleExpanded: () {},
                    onWeightsChanged: controller.setWeights,
                    onCorridorChanged: controller.setCorridorKm,
                    onReset: controller.resetWeights,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
