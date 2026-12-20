import 'package:material_ui/material_ui.dart';

import '../../state/travo_controller.dart';
import '../../widgets/corridor_map.dart';

class LiveMapPage extends StatelessWidget {
  final TravoController controller;

  const LiveMapPage({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return CorridorMapWidget(
      places: c.places,
      drivers: c.drivers,
      selectedDriver: c.selectedDriver,
      pickup: c.pickup,
      drop: c.drop,
      livePositions: c.livePositions,
      corridors: c.density,
      initialShowDemand: c.showDemand,
      expand: true,
      showHeader: false,
    );
  }
}
