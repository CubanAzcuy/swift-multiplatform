/*
 * Copyright 2026 The Android Open Source Project
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
// Modified for SwiftMultiplatform: the test page of video playback.
import SwiftMultiplatformFoundation
import SwiftMultiplatformVideo
#if os(Linux)
import SwiftMultiplatformVideoMpv
#endif
import SwiftMultiplatform
import SwiftMultiplatformCupertino
import SwiftMultiplatformMaterial3
import SwiftMultiplatformRuntime

/// True while the video is to have the whole window: full screen, or the picture in picture corner.
let videoFillsWindow = mutableStateOf(false)

private let clip = MediaSource("asset:clip.mp4", title: "Test card", subtitles: [SubtitleFile("asset:clip_es.vtt", language: "es")])

/// A 16 second clip made with ffmpeg (test card, two tone tracks, English captions inside, Spanish beside), or any address.
@Composable
func VideoScreen() {
    let background = remember { mutableStateOf(false) }, mode = remember { mutableStateOf(VideoContentMode.fit) }
    let address = remember { mutableStateOf("") }, source = remember { mutableStateOf(clip) }
    let player = rememberVideoPlayer(options: PlayerOptions(mediaSession: true, backgroundPlayback: background.value, pictureInPicture: !background.value))
    LaunchedEffect(ObjectIdentifier(player), source.value) { _ in player.open(source.value) }
    let s = player.snapshot.value, whole = s.isFullScreen || s.isPictureInPicture
    SideEffect { if videoFillsWindow.value != whole { videoFillsWindow.value = whole } }
    DisposableEffect(true) { return { videoFillsWindow.value = false } }
    Column(Modifier.empty.fillMaxSize(), spacing: 8) {
        VideoPlayer(engine: player, modifier: whole ? Modifier.empty.fillMaxSize() : Modifier.empty.fillMaxWidth().height(232), contentMode: mode.value)
        if !whole {
            Column(Modifier.empty.fillMaxWidth().padding(horizontal: pagePadding), spacing: 8) {
                OutlinedTextField(value: address.value, onValueChange: { address.value = $0 }, modifier: Modifier.empty.fillMaxWidth(),
                                  label: { SwiftMultiplatformMaterial3.Text("Address of a video (MP4, HLS, DASH)") }, singleLine: true)
                Row(spacing: 8) {
                    SwiftMultiplatformMaterial3.Button(onClick: { if !address.value.isEmpty { source.value = MediaSource(address.value, title: "From the field") } }) { SwiftMultiplatformMaterial3.Text("Open") }
                    SwiftMultiplatformMaterial3.Button(onClick: { if source.value == clip { player.open(clip) } else { source.value = clip } }) { SwiftMultiplatformMaterial3.Text("The clip") }
                }
                Row(spacing: 8) {
                    for (name, m) in [("Fit", VideoContentMode.fit), ("Fill", .fill), ("Stretch", .stretch)] {
                        key(name) { TextButton(onClick: { mode.value = m }) { SwiftMultiplatformMaterial3.Text(mode.value == m ? "\(name) ✓" : name) } }
                    }
                }
                Row(spacing: 12, verticalAlignment: .center) {
                    Switch(checked: background.value, onCheckedChange: { background.value = $0 })
                    SwiftMultiplatformMaterial3.Text("Play on after leaving the app")
                }
                SwiftMultiplatformMaterial3.Text("\(s.videoWidth) × \(s.videoHeight), \(s.tracks.count) tracks, \(s.state)")
            }
        }
    }
}
