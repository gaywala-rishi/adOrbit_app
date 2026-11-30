import 'package:flutter_test/flutter_test.dart';
import 'package:adscreen_revenue/core/services/playing_content_notifier.dart';
import 'package:adscreen_revenue/domain/models/playlist_content.dart';

void main() {
  tearDown(() {
    PlayingContentNotifier.notifier.value = <String, ActivePlayingItem>{};
  });

  test('tracks currently playing item per region and updates in real time', () {
    final owner = Object();
    final item0 = PlaylistContent(
      contentId: 'c1',
      url: 'https://example.com/1.mp4',
      type: 'video',
      durationSeconds: 10,
      regionId: 'AD_1',
      order: 0,
    );
    final item1 = PlaylistContent(
      contentId: 'c2',
      url: 'https://example.com/2.mp4',
      type: 'video',
      durationSeconds: 10,
      regionId: 'AD_1',
      order: 1,
    );

    int notifications = 0;
    void listener() => notifications++;
    PlayingContentNotifier.notifier.addListener(listener);
    addTearDown(() => PlayingContentNotifier.notifier.removeListener(listener));

    PlayingContentNotifier.setPlaying(
      regionId: 'AD_1',
      content: item0,
      owner: owner,
    );
    expect(
      PlayingContentNotifier.isContentPlaying(
        item0,
        PlayingContentNotifier.notifier.value,
      ),
      isTrue,
    );
    expect(
      PlayingContentNotifier.isContentPlaying(
        item1,
        PlayingContentNotifier.notifier.value,
      ),
      isFalse,
    );

    PlayingContentNotifier.setPlaying(
      regionId: 'AD_1',
      content: item1,
      owner: owner,
    );
    expect(notifications, 2);
    expect(
      PlayingContentNotifier.isContentPlaying(
        item0,
        PlayingContentNotifier.notifier.value,
      ),
      isFalse,
    );
    expect(
      PlayingContentNotifier.isContentPlaying(
        item1,
        PlayingContentNotifier.notifier.value,
      ),
      isTrue,
    );
  });

  test('clearForRegion only clears if owned by the disposing player', () {
    final oldOwner = Object();
    final newOwner = Object();
    final item = PlaylistContent(
      contentId: 'c1',
      url: 'https://example.com/1.mp4',
      type: 'video',
      durationSeconds: 10,
      regionId: 'AD_1',
      order: 0,
    );

    PlayingContentNotifier.setPlaying(
      regionId: 'AD_1',
      content: item,
      owner: newOwner,
    );
    PlayingContentNotifier.clearForRegion(
      regionId: 'AD_1',
      owner: oldOwner,
    );
    expect(
      PlayingContentNotifier.isContentPlaying(
        item,
        PlayingContentNotifier.notifier.value,
      ),
      isTrue,
    );

    PlayingContentNotifier.clearForRegion(
      regionId: 'AD_1',
      owner: newOwner,
    );
    expect(
      PlayingContentNotifier.isContentPlaying(
        item,
        PlayingContentNotifier.notifier.value,
      ),
      isFalse,
    );
  });
}

