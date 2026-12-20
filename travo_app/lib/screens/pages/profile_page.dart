import 'package:material_ui/material_ui.dart';

import '../../state/travo_controller.dart';
import 'advanced_demo_page.dart';

const List<String> _kDayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

class ProfilePage extends StatefulWidget {
  final TravoController controller;

  const ProfilePage({super.key, required this.controller});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _contactsCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.controller.userName);
    _emailCtrl = TextEditingController(text: widget.controller.userEmail);
    _contactsCtrl =
        TextEditingController(text: widget.controller.emergencyContacts);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _contactsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Profile', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),

            // 1. You
            Text('You', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: colorScheme.primaryContainer,
                          foregroundColor: colorScheme.primary,
                          child: Text(
                            c.userName.isNotEmpty ? c.userName[0] : 'T',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.userName,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                c.emailVerified
                                    ? 'Verified office email'
                                    : 'Unverified',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Full name',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _emailCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Office or college email',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _contactsCtrl,
                      decoration: const InputDecoration(
                        labelText: 'SOS emergency contacts',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(
                        onPressed: () {
                          c.updateProfile(
                            name: _nameCtrl.text,
                            email: _emailCtrl.text,
                            contacts: _contactsCtrl.text,
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Profile saved.')),
                          );
                        },
                        child: const Text('Save'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 2. Commute defaults
            Text(
              'Commute defaults',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: 190,
                          child: DropdownButtonFormField<int>(
                            key: ValueKey('prof_wait_${c.maxWaitMinutes}'),
                            initialValue: c.maxWaitMinutes,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Happy to wait',
                              isDense: true,
                            ),
                            items: const [5, 10, 15, 20, 30]
                                .map(
                                  (m) => DropdownMenuItem(
                                    value: m,
                                    child: Text('≤ $m min'),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) c.setMaxWaitMinutes(v);
                            },
                          ),
                        ),
                        SizedBox(
                          width: 190,
                          child: DropdownButtonFormField<int>(
                            key: ValueKey('prof_flex_${c.flexMinutes}'),
                            initialValue: c.flexMinutes,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Time can shift by',
                              isDense: true,
                            ),
                            items: const [5, 10, 15, 20, 25, 30, 45, 60]
                                .map(
                                  (m) => DropdownMenuItem(
                                    value: m,
                                    child: Text('± $m min'),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) c.setFlexMinutes(v);
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < _kDayLabels.length; i++)
                          FilterChip(
                            label: Text(_kDayLabels[i]),
                            selected: c.selectedDays.contains(i),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            onSelected: (_) => c.toggleDay(i),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 3. Safety
            Text('Safety', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Verified only'),
                    subtitle: const Text(
                      'Only match drivers with a verified office or college email',
                    ),
                    value: c.verifiedOnly,
                    onChanged: c.setVerifiedOnly,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Women drivers only'),
                    subtitle: const Text(
                      'Applies to both morning and return rides',
                    ),
                    value: c.womenOnly,
                    onChanged: c.setWomenOnly,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    title: const Text('Dark Theme'),
                    subtitle: const Text(
                      'Switch between light and dark appearance',
                    ),
                    value: c.themeMode == ThemeMode.dark,
                    onChanged: (isDark) => c.setThemeMode(
                      isDark ? ThemeMode.dark : ThemeMode.light,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 4. Advanced (demo)
            Text(
              'Advanced (demo)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: Icon(
                  Icons.science_outlined,
                  color: colorScheme.primary,
                ),
                title: const Text(
                  'Advanced (demo)',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Tune ranking weights and route match width',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdvancedDemoPage(controller: c),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
