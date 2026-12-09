# Architecture

```
Yanagi.app
  InputMethodKit → SwiftUI candidate window and settings
  MozcBridge → Swift Mach IPC client + SwiftProtobuf
                      │
                      ▼
             mozc-server-macos
               conversion, dictionary, learning
```

InputMethodKit delivers key events to `YanagiInputController` and the controller renders Mozc's preedit, candidates and committed text. Each input controller has its own Mozc session. The SwiftUI candidate panel is non-activating so the host application keeps input focus.

## OS integration: InputMethodKit

`IMKInputController` is the class every macOS IME derives from. It receives
key events, owns the client-side composition state, and is responsible for
committing text into the target application via `IMKTextInput`.

Two IMKit specifics matter for the design:

1. `IMKCandidates`, Apple's built-in candidate window, is **not** used. Its
   styling is fixed and does not give us the layout freedom the product is
   built around. We host our own `NSPanel` instead.
2. Caret geometry comes from
   `attributesForCharacterIndex(_:lineHeightRectangle:)`. This is the only
   documented way to place the candidate window under the caret across
   arbitrary apps.

Yanagi uses a release build and an identifier containing `.inputmethod.` for input source registration. It registers the bundle via `TISRegisterInputSource` and adds its own bundle to the enabled input-source preferences. Logging in again refreshes the input-source menu. The registration history and the macOS behavior behind it are recorded in the original project. [nagi issue #33](https://github.com/nv-leo/nagi/issues/33)

## IPC

`MozcBridge` bridges synchronous InputMethodKit callbacks to the shared Swift IPC client. The client looks up `org.mozc.inputmethod.Japanese.Converter.session` via `bootstrap_look_up`. Each request sends an out-of-line protobuf `Input` using Mach message ID 3 and receives an `Output`. A key callback shares a 200 ms wait limit across its IPC calls. Session creation runs in the background on activation or on input without a session. Keys pass through to the host while a session is pending. After a transport failure, the frontend clears stale composition and briefly backs off across controllers before attempting a new session.

The Homebrew-managed LaunchAgent starts Mozc on demand. Setup and upgrades follow the [server README](https://github.com/topazape/mozc-server-macos#readme). The service name is shared with OSS Mozc, so only one registration can supply that service in a login session.

## Data ownership

Mozc reads the logged-in user's `~/Library/Application Support/Mozc` profile, including `user_dictionary.db`, configuration and learning data. Yanagi's presentation preferences and emoji recents belong to its own preference domain, `com.topazape.inputmethod.yanagi`. The current server removed the dictionary import IPC command. Yanagi displays the reason for the temporary editing pause in the dictionary tab.

The bundled NagiConverter and the Homebrew Mozc server resolve the same profile directory. When switching from nagi, avoid running both converters against the same profile. Yanagi uses its own preference domain and starts with its own frontend settings.
