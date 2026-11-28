import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/market_widgets.dart';
import '../../market/presentation/market_cubit.dart';
import 'settings_cubit.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final (theme, compact) = context.watch<SettingsCubit>().state;
    final settings = context.read<SettingsCubit>();
    final connection = context.select(
      (MarketCubit cubit) => cubit.state.connection,
    );
    return MarketList(
      children: [
        const SectionTitle('Appearance'),
        for (final mode in ThemeMode.values)
          ListTile(
            title: Text(switch (mode) {
              ThemeMode.system => 'Follow system',
              ThemeMode.light => 'Light',
              ThemeMode.dark => 'Dark',
            }),
            selected: theme == mode,
            trailing: theme == mode ? const Icon(Icons.check) : null,
            onTap: () => settings.theme(mode),
          ),
        SwitchListTile(
          title: const Text('Compact quote rows'),
          value: compact,
          onChanged: settings.compact,
        ),
        const SectionTitle('Streaming'),
        ListTile(
          title: const Text('Connection status'),
          subtitle: Text(connection.name),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: context.read<MarketCubit>().reconnect,
            child: const Text('Reconnect'),
          ),
        ),
      ],
    );
  }
}
