import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_avatar.dart';
import '../state/call_provider.dart';

class MinimizedCallOverlay extends StatefulWidget {
  const MinimizedCallOverlay({super.key});

  @override
  State<MinimizedCallOverlay> createState() => _MinimizedCallOverlayState();
}

class _MinimizedCallOverlayState extends State<MinimizedCallOverlay> {
  static const double _w = 128;
  static const double _h = 172;

  Offset? _pos;

  @override
  Widget build(BuildContext context) {
    final call = context.watch<CallProvider>();
    if (!call.isActive || !call.minimized) return const SizedBox.shrink();

    final media = MediaQuery.of(context);
    final size = media.size;
    final top = media.padding.top + 8;
    final pos = _pos ?? Offset(size.width - _w - 12, top);
    final clamped = Offset(
      pos.dx.clamp(8.0, size.width - _w - 8),
      pos.dy.clamp(top, size.height - _h - 8),
    );

    final showVideo = call.isVideo && call.hasRemoteVideo;

    return Positioned(
      left: clamped.dx,
      top: clamped.dy,
      child: GestureDetector(
        onTap: call.maximize,
        onPanUpdate: (d) => setState(() {
          _pos = (_pos ?? clamped) + d.delta;
        }),
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(14),
          color: const Color(0xFF0E1116),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              width: _w,
              height: _h,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (showVideo)
                    RTCVideoView(
                      call.remoteRenderer,
                      objectFit:
                          RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                    )
                  else
                    _voiceTile(call),
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.55),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.open_in_full,
                            color: Colors.white,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _statusLabel(call),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 8,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Material(
                        color: AppColors.danger,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: call.hangup,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(
                              Icons.call_end,
                              color: Colors.white,
                              size: 20,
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

  Widget _voiceTile(CallProvider call) {
    return Container(
      color: const Color(0xFF0E1116),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppAvatar(name: call.peerName, radius: 26),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              call.peerName.isEmpty ? 'Call' : call.peerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _statusLabel(CallProvider call) {
    switch (call.state) {
      case CallState.outgoing:
        return 'Calling…';
      case CallState.connecting:
        return 'Connecting…';
      case CallState.connected:
        return _formatDuration(call.callDuration);
      default:
        return 'In call';
    }
  }

  String _formatDuration(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = two(d.inMinutes.remainder(60));
    final s = two(d.inSeconds.remainder(60));
    return h > 0 ? '${two(h)}:$m:$s' : '$m:$s';
  }
}
