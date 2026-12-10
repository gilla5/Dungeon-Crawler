import 'package:flutter/material.dart';

import '../audio/game_audio.dart';
import '../save/settings_save.dart';
import '../ui/game_colors.dart';
import 'game_settings.dart';

class SettingsDialog extends StatefulWidget {
  const SettingsDialog({super.key});

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late GameSettings _workingSettings;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _workingSettings = GameSettingsController.instance.value;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _applyAndSave() {
    GameSettingsController.instance.update(_workingSettings);
    Navigator.of(context).pop();
  }

  /// Puts the defaults in the working copy. Like every other control here,
  /// it takes effect only on SAVE & CLOSE.
  void _resetDefaults() {
    setState(() {
      _workingSettings = const GameSettings();
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context).size;
    final dialogWidth = (media.width * 0.92).clamp(280.0, 520.0);
    final dialogHeight = (media.height * 0.88).clamp(340.0, 580.0);

    return Dialog(
      backgroundColor: GameColors.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: GameColors.gold, width: 1.5),
      ),
      child: Container(
        width: dialogWidth,
        height: dialogHeight,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Header
            Row(
              children: [
                const Icon(
                  Icons.settings_suggest_rounded,
                  color: GameColors.gold,
                  size: 24,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'GAME SETTINGS',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: GameColors.gold,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Tab Navigation (Scrollable on small screens)
            TabBar(
              controller: _tabController,
              indicatorColor: GameColors.gold,
              labelColor: GameColors.gold,
              unselectedLabelColor: Colors.white54,
              isScrollable: media.width < 450,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
              tabs: const [
                Tab(icon: Icon(Icons.tune_rounded, size: 18), text: 'CONTROLS'),
                Tab(
                  icon: Icon(Icons.wb_sunny_outlined, size: 18),
                  text: 'DISPLAY',
                ),
                Tab(
                  icon: Icon(Icons.volume_up_outlined, size: 18),
                  text: 'AUDIO',
                ),
                Tab(
                  icon: Icon(Icons.sports_esports_outlined, size: 18),
                  text: 'GAMEPLAY',
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildControlsTab(),
                  _buildDisplayTab(),
                  _buildAudioTab(),
                  _buildGameplayTab(),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Footer Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  onPressed: _resetDefaults,
                  icon: const Icon(
                    Icons.restart_alt_rounded,
                    color: Colors.white54,
                    size: 18,
                  ),
                  label: const Text(
                    'RESET',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GameColors.ember,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                      side: const BorderSide(color: GameColors.gold),
                    ),
                  ),
                  onPressed: _applyAndSave,
                  child: const Text(
                    'SAVE & CLOSE',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsTab() {
    return ListView(
      children: [
        _buildSliderTile(
          title: 'JOYSTICK SENSITIVITY',
          subtitle: 'Adjust movement speed and responsiveness multiplier',
          icon: Icons.speed_rounded,
          value: _workingSettings.joystickSensitivity,
          min: SettingsSave.minJoystickSensitivity,
          max: SettingsSave.maxJoystickSensitivity,
          divisions: 15,
          valueLabel:
              '${_workingSettings.joystickSensitivity.toStringAsFixed(1)}x',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(
                joystickSensitivity: val,
              );
            });
          },
        ),
        const Divider(color: Colors.white12, height: 20),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(
            Icons.touch_app_outlined,
            color: GameColors.gold,
          ),
          title: const Text(
            'ON-SCREEN CONTROLS',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          subtitle: const Text(
            'Show the joystick and the attack and defend buttons',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
          activeThumbColor: GameColors.gold,
          value: _workingSettings.showVirtualJoystick,
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(
                showVirtualJoystick: val,
              );
            });
          },
        ),
      ],
    );
  }

  Widget _buildDisplayTab() {
    return ListView(
      children: [
        _buildSliderTile(
          title: 'DUNGEON BRIGHTNESS',
          subtitle: 'Adjust ambient lighting level in dark dungeon corridors',
          icon: Icons.wb_sunny_rounded,
          value: _workingSettings.brightness,
          min: SettingsSave.minBrightness,
          max: SettingsSave.maxBrightness,
          divisions: 18,
          valueLabel: '${(_workingSettings.brightness * 100).round()}%',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(brightness: val);
            });
          },
        ),
        const Divider(color: Colors.white12, height: 20),
        _buildSliderTile(
          title: 'CAMERA ZOOM',
          subtitle: 'Adjust field of view distance to hero character',
          icon: Icons.zoom_in_rounded,
          value: _workingSettings.cameraZoom,
          min: SettingsSave.minCameraZoom,
          max: SettingsSave.maxCameraZoom,
          divisions: 7,
          valueLabel: '${_workingSettings.cameraZoom.toStringAsFixed(1)}x',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(cameraZoom: val);
            });
          },
        ),
        const Divider(color: Colors.white12, height: 20),
        const Text(
          'VISUAL STYLE PRESET',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: SettingsSave.visualPresets.values.map((preset) {
            final isSelected = _workingSettings.visualPreset == preset;
            return ChoiceChip(
              label: Text(preset),
              selected: isSelected,
              selectedColor: GameColors.ember,
              backgroundColor: const Color(0xFF2A2017),
              labelStyle: TextStyle(
                color: isSelected ? GameColors.gold : Colors.white70,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                fontSize: 11,
              ),
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _workingSettings = _workingSettings.copyWith(
                      visualPreset: preset,
                    );
                  });
                }
              },
            );
          }).toList(),
        ),
      ],
    );
  }

  /// Lets the player hear the volume the sliders are at now, before it is
  /// saved: one blow, as loud as blows would be. Called as a volume slider
  /// is let go, and not while it moves, which would be a blow a notch.
  void _previewVolume(double _) {
    gameSounds.preview(Sfx.hit, _workingSettings);
  }

  Widget _buildAudioTab() {
    return ListView(
      children: [
        _buildSliderTile(
          title: 'MASTER VOLUME',
          subtitle: 'Everything: the dungeon ambience and every sound effect',
          icon: Icons.volume_up_rounded,
          value: _workingSettings.masterVolume,
          min: SettingsSave.minVolume,
          max: SettingsSave.maxVolume,
          divisions: 20,
          valueLabel: '${(_workingSettings.masterVolume * 100).round()}%',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(masterVolume: val);
            });
          },
          onChangeEnd: _previewVolume,
        ),
        const Divider(color: Colors.white12, height: 20),
        _buildSliderTile(
          title: 'SOUND EFFECTS (SFX)',
          subtitle: 'Combat, pickup, level-up, victory and defeat sounds',
          icon: Icons.graphic_eq_rounded,
          value: _workingSettings.sfxVolume,
          min: SettingsSave.minVolume,
          max: SettingsSave.maxVolume,
          divisions: 20,
          valueLabel: '${(_workingSettings.sfxVolume * 100).round()}%',
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(sfxVolume: val);
            });
          },
          onChangeEnd: _previewVolume,
        ),
        const SizedBox(height: 4),
        // What the sliders do not say for themselves. Like every setting
        // here these take effect on SAVE & CLOSE, so the ambience that may
        // be playing behind the dialog does not move with the slider.
        const Text(
          'Let go of a slider to hear a blow at that volume. '
          'At 0% nothing is played.',
          style: TextStyle(color: Colors.white54, fontSize: 11),
        ),
      ],
    );
  }

  Widget _buildGameplayTab() {
    return ListView(
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(
            Icons.lightbulb_outline_rounded,
            color: GameColors.gold,
          ),
          title: const Text(
            'SHOW HINTS & TIPS',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          subtitle: const Text(
            'Display helpful controls and dungeon survival tips during gameplay',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
          activeThumbColor: GameColors.gold,
          value: _workingSettings.showHints,
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(showHints: val);
            });
          },
        ),
        const Divider(color: Colors.white12, height: 20),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(
            Icons.monitor_heart_outlined,
            color: GameColors.gold,
          ),
          title: const Text(
            'PERFORMANCE & FPS COUNTER',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
          subtitle: const Text(
            'Display real-time frame rate (FPS) overlay in game window',
            style: TextStyle(color: Colors.white70, fontSize: 11),
          ),
          activeThumbColor: GameColors.gold,
          value: _workingSettings.showFps,
          onChanged: (val) {
            setState(() {
              _workingSettings = _workingSettings.copyWith(showFps: val);
            });
          },
        ),
      ],
    );
  }

  Widget _buildSliderTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required double value,
    required double min,
    required double max,
    required int divisions,
    required String valueLabel,
    required ValueChanged<double> onChanged,
    ValueChanged<double>? onChangeEnd,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: GameColors.gold, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: GameColors.wood,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: GameColors.gold),
              ),
              child: Text(
                valueLabel,
                style: const TextStyle(
                  color: GameColors.gold,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: GameColors.ember,
            inactiveTrackColor: Colors.white12,
            thumbColor: GameColors.gold,
            overlayColor: GameColors.gold.withValues(alpha: 0.2),
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: divisions,
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
      ],
    );
  }
}
