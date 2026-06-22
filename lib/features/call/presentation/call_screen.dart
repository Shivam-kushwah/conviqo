import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_avatar.dart';
import '../state/call_provider.dart';

class CallScreen extends StatefulWidget {
  const CallScreen({super.key});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  bool _localMain = false;

  @override
  Widget build(BuildContext context) {
    final call = context.watch<CallProvider>();
    final showVideo =
        call.isVideo &&
        (call.state == CallState.connected ||
            call.state == CallState.connecting);

    final remoteReady = showVideo && call.hasRemoteVideo;
    final localReady = showVideo && call.hasLocalVideo && call.camEnabled;

    final bool mainIsLocal = _localMain && localReady;
    final Widget mainView;
    final RTCVideoRenderer? pipRenderer;
    final bool pipMirror;

    if (mainIsLocal) {
      mainView = _videoView(call.localRenderer, mirror: true);
      pipRenderer = remoteReady ? call.remoteRenderer : null;
      pipMirror = false;
    } else if (remoteReady) {
      mainView = _videoView(call.remoteRenderer, mirror: false);
      pipRenderer = localReady ? call.localRenderer : null;
      pipMirror = true;
    } else {
      mainView = _peerHeader(call);
      pipRenderer = localReady ? call.localRenderer : null;
      pipMirror = true;
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.read<CallProvider>().minimize();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0E1116),
        body: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(child: mainView),
              if (pipRenderer != null)
                Positioned(
                  right: 16,
                  top: 16,
                  width: 110,
                  height: 160,
                  child: GestureDetector(
                    onTap: () => setState(() => _localMain = !_localMain),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: _videoView(pipRenderer, mirror: pipMirror),
                          ),
                          const Positioned(
                            right: 4,
                            bottom: 4,
                            child: Icon(
                              Icons.swap_horiz,
                              color: Colors.white70,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned(
                top: 8,
                left: 4,
                child: IconButton(
                  icon: const Icon(Icons.expand_more, color: Colors.white),
                  tooltip: 'Minimize',
                  onPressed: () => context.read<CallProvider>().minimize(),
                ),
              ),
              Positioned(
                top: 24,
                left: 0,
                right: 0,
                child: Center(child: _statusText(call)),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 28,
                child: call.state == CallState.incoming
                    ? _incomingControls(call)
                    : _activeControls(call),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _videoView(RTCVideoRenderer renderer, {required bool mirror}) {
    return RTCVideoView(
      renderer,
      mirror: mirror,
      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
    );
  }

  Widget _peerHeader(CallProvider call) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AppAvatar(name: call.peerName, radius: 56),
        const SizedBox(height: 20),
        Text(
          call.peerName.isEmpty ? 'Conviqo call' : call.peerName,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _statusText(CallProvider call) {
    final label = switch (call.state) {
      CallState.outgoing => 'Calling…',
      CallState.incoming =>
        call.isVideo ? 'Incoming video call' : 'Incoming voice call',
      CallState.connecting => 'Connecting…',
      CallState.connected => _formatDuration(call.callDuration),
      _ => '',
    };
    if (label.isEmpty) return const SizedBox.shrink();
    return Text(
      label,
      style: TextStyle(
        color: Colors.white.withValues(alpha: 0.85),
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  String _formatDuration(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = two(d.inMinutes.remainder(60));
    final s = two(d.inSeconds.remainder(60));
    return h > 0 ? '${two(h)}:$m:$s' : '$m:$s';
  }

  Widget _incomingControls(CallProvider call) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _circleButton(
          icon: Icons.call_end,
          color: AppColors.danger,
          label: 'Decline',
          onTap: call.rejectCall,
        ),
        _circleButton(
          icon: Icons.call,
          color: const Color(0xFF2BB673),
          label: 'Accept',
          onTap: call.acceptCall,
        ),
      ],
    );
  }

  Widget _activeControls(CallProvider call) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _smallToggle(
              icon: call.micEnabled ? Icons.mic : Icons.mic_off,
              active: !call.micEnabled,
              onTap: call.toggleMute,
            ),
            const SizedBox(width: 18),
            _smallToggle(
              icon: call.speakerOn ? Icons.volume_up : Icons.volume_off,
              active: !call.speakerOn,
              onTap: call.toggleSpeaker,
            ),
            if (call.isVideo) ...[
              const SizedBox(width: 18),
              _smallToggle(
                icon: call.camEnabled ? Icons.videocam : Icons.videocam_off,
                active: !call.camEnabled,
                onTap: call.toggleCamera,
              ),
              const SizedBox(width: 18),
              _smallToggle(
                icon: Icons.cameraswitch,
                active: false,
                onTap: call.switchCamera,
              ),
            ],
          ],
        ),
        const SizedBox(height: 28),
        _circleButton(
          icon: Icons.call_end,
          color: AppColors.danger,
          label: 'End',
          onTap: call.hangup,
        ),
      ],
    );
  }

  Widget _circleButton({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: color,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Icon(icon, color: Colors.white, size: 30),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
      ],
    );
  }

  Widget _smallToggle({
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Material(
      color: active ? Colors.white : Colors.white24,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Icon(
            icon,
            color: active ? Colors.black87 : Colors.white,
            size: 24,
          ),
        ),
      ),
    );
  }
}
