# Apple TV: sizes, colors and motion of Apple's controls

SwiftUI on the tvOS 26 simulator, 1920 x 1080 points, black or white ground (2026-12-22). Apple's page is `MacTestApp/TVApp/Sources/NativePage.swift` (`MC_PAGE=native`, `native-list`, `native-tabs`, `native-long`, `native-fonts`), ours is `ours…` in `App.swift`; `RemoteTests.testNativeReference` photographs both. Our look is `cupertino/TVControls.swift`. Not compared on a real Apple TV.

| What | Size | At rest | With the focus |
|---|---|---|---|
| Button (automatic, bordered, prominent look the same) | 66 high, 30 at the sides, capsule, 29 pt medium | dark 24/255 on black, light 234 on white | 4 pt larger on every side, dark 199, light 255, black text; the content grows along |
| Small button | 50 high, 25 pt | same | same |
| Plain, borderless | text only, no padding | nothing | the same platter, 30 pt beyond the text |
| Disabled | as above | same fill, text 40 % | not reachable |
| Toggle | 66 high, "On" / "Off" at the end | as a button; in a list no fill | as a button |
| Segmented control | 83 high glass, parts 66 high inset 8.5 | chosen part 20 % white / black | white; moving the focus chooses |
| Text field | 72 high capsule, prompt 29 pt, text 38 pt | half black / white | dark 230, light 255; select opens the keyboard |
| Progress bar | 10 high | dark 202 on nothing, light 249 on 233 | - |
| List row | 66 high, 80 apart, 20 at the sides, no cards or lines | nothing | 99 % white, black text |
| Section header | 38 pt, 40 %, right over the first row; a footer is one more row | | |
| Page title | 57 pt bold gray, middle 92 from the top, content from 145 | | |
| Tabs | glass capsule 67 high, 46 from the top, icon and 25 pt semibold | chosen 20 % | white; moving the focus changes the page |
| Alert | glass card 500 wide, buttons 440 x 66, 16 apart, cancel last | Delete tinted red | Delete red with white text |
| Menu, picker, context menu | 450 wide, radius 55, 12 under the button, rows 66 without gaps, 22 around, divider 30, 25 pt text | the darker glass of cards (12 on black) | white, Delete red; the first item has the focus |
| Confirmation dialog | as the alert, always with Cancel | | |
| Sheet | glass card as large as its content | page dimmed 60 % dark, 45 % light | |
| Card (`.card`) | the content with its own padding, radius 24 | 25/255 on black | a tenth larger, 64/255, a light from above, a bright edge |
| Poster (borderless button with a picture) | picture, title 29 pt below | the picture | a tenth larger with the same light; the title moves down to make room |
| Tabs over a long page | the page starts at 155 | - | the bar leaves with what is scrolled and is back at the top |
| Sidebar (`.sidebarAdaptable`) | glass card 340 wide at 35, 35, rows 302 x 66, 10 apart, section titles 69 high | chosen 12 %; the page behind at 60 % | white; select goes into the page, where only the tab's name is left at the top; left and Menu bring it back |
| Search page | text 57 pt at 93, letters 46 pt, 54 apart, at 195, suggestions 66 high at 303, line at 378 | 60 % | a white platter 66 x 78, the letter a quarter larger; the first letter has the focus |

Shadow of what has the focus: black 57 %, 12 down, sigma 16.
Motion: in 0.125 s (0.25, 0.1, 0.25, 1); out: the white goes at once, the size in 0.33 s ease in and out; select sinks 3 of the 4 pt in 0.09 s and comes back in 0.14 s.
Scrolling: a list keeps about 20.5 % of its height free above and below the row with the focus; a row of cards scrolls only until the card is fully visible.

Not in ours: the search page's other keyboards (Play/Pause changes them), dictation and other alphabets. The lean after the finger was written without a real remote (the simulator has none): 5 degrees is a guess.

On purpose different: a destructive button at rest has red text on gray (Apple's is red on red and can't be read), typed text is centered in its field (Apple's sits too high); a sheet has 40 pt around its content (Apple's cuts off what reaches its corners).
