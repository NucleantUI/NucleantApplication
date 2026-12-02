//
//  LinuxKeyMap.swift
//  NucleantApplication
//
#if os(Linux)
import CWayland
import NucleantWindow

/// Turns an evdev key code into the `keyCode` / `characters` pair every
/// window reports, and a modifier mask into the modifiers it reports them
/// with.
///
/// `keyCode` is the macOS virtual key code (`NSEvent.keyCode`), the code
/// space the UI layer reads keys in on every platform — as `Win32KeyMap`,
/// `AndroidKeyMap`, `HIDKeyMap` and `BrowserKeyMap` do for theirs. The evdev
/// code (`wl_keyboard.key`, or an X11 keycode less 8) names the physical key
/// whatever the layout, as a Mac key code does, so it translates one to one.
/// It is passed on nowhere itself: its numbers overlap the Mac's, so a text
/// field would read `KEY_COMMA` (51) as Backspace (0x33) and `KEY_J` (36) as
/// Return (0x24).
///
/// `characters` is harder. Wayland does not send characters: the layout
/// that turns a key into a symbol arrives separately as an mmap-able xkb
/// keymap — interpreting which properly means linking libxkbcommon. That's a
/// dependency this target doesn't take: it would be a second system library
/// to install for a `characters` field the widget layer treats as a
/// convenience next to the authoritative `keyCode`.
///
/// So what's here is a US QWERTY table, which is right for the common case
/// and wrong for anyone typing on AZERTY or with a compose key. The
/// `keyCode` is layout-independent and always correct; anything that needs
/// real text input (IME, dead keys, non-Latin scripts) wants libxkbcommon
/// plus `zwp_text_input_v3`, at which point this table should go away rather
/// than grow.
enum LinuxKeyMap {

    /// A key the table doesn't know, as on the other platforms: still
    /// reported, so its characters reach the window.
    static let unknownKeyCode: UInt16 = 0xFFFF

    /// Standard xkb modifier indices: the eight core X11 modifiers, in X11's
    /// order, which every keymap in practice puts first — Shift, Lock,
    /// Control, Mod1 (Alt), Mod2 (Num Lock), Mod3, Mod4 (Super), Mod5
    /// (AltGr). `wl_keyboard.modifiers` masks are in these, and an X11 key or
    /// button event's `state` carries the same bits.
    static let shiftBit: UInt32 = 1 << 0
    static let capsLockBit: UInt32 = 1 << 1
    static let controlBit: UInt32 = 1 << 2
    static let altBit: UInt32 = 1 << 3

    /// The modifiers a press is reported with, from the mask of the
    /// modifiers held. Ctrl is the command key, as on Windows and in the
    /// tray menu's shortcuts, and Alt is Option. Super, which the desktop
    /// keeps for itself, is neither; AltGr types characters and is not a
    /// modifier here.
    static func modifiers(mask: UInt32) -> MenuBar.Modifiers {
        var modifiers: MenuBar.Modifiers = []
        if mask & shiftBit != 0 { modifiers.insert(.shift) }
        if mask & controlBit != 0 { modifiers.insert(.command) }
        if mask & altBit != 0 { modifiers.insert(.option) }
        return modifiers
    }

    /// The key's macOS virtual key code, or `unknownKeyCode`.
    static func keyCode(forKey key: UInt32) -> UInt16 {
        codes[key] ?? unknownKeyCode
    }

    static func characters(forKey key: UInt32, shift: Bool, capsLock: Bool) -> String? {
        if let letter = letters[key] {
            // Caps lock and shift both uppercase, and cancel each other out.
            return (shift != capsLock) ? letter.uppercased() : letter
        }
        if let pair = symbols[key] {
            return shift ? pair.shifted : pair.plain
        }
        return named[key]
    }

    private static let letters: [UInt32: String] = [
        UInt32(KEY_A): "a", UInt32(KEY_B): "b", UInt32(KEY_C): "c", UInt32(KEY_D): "d",
        UInt32(KEY_E): "e", UInt32(KEY_F): "f", UInt32(KEY_G): "g", UInt32(KEY_H): "h",
        UInt32(KEY_I): "i", UInt32(KEY_J): "j", UInt32(KEY_K): "k", UInt32(KEY_L): "l",
        UInt32(KEY_M): "m", UInt32(KEY_N): "n", UInt32(KEY_O): "o", UInt32(KEY_P): "p",
        UInt32(KEY_Q): "q", UInt32(KEY_R): "r", UInt32(KEY_S): "s", UInt32(KEY_T): "t",
        UInt32(KEY_U): "u", UInt32(KEY_V): "v", UInt32(KEY_W): "w", UInt32(KEY_X): "x",
        UInt32(KEY_Y): "y", UInt32(KEY_Z): "z",
    ]

    private static let symbols: [UInt32: (plain: String, shifted: String)] = [
        UInt32(KEY_1): ("1", "!"), UInt32(KEY_2): ("2", "@"), UInt32(KEY_3): ("3", "#"),
        UInt32(KEY_4): ("4", "$"), UInt32(KEY_5): ("5", "%"), UInt32(KEY_6): ("6", "^"),
        UInt32(KEY_7): ("7", "&"), UInt32(KEY_8): ("8", "*"), UInt32(KEY_9): ("9", "("),
        UInt32(KEY_0): ("0", ")"),

        UInt32(KEY_MINUS): ("-", "_"),
        UInt32(KEY_EQUAL): ("=", "+"),
        UInt32(KEY_LEFTBRACE): ("[", "{"),
        UInt32(KEY_RIGHTBRACE): ("]", "}"),
        UInt32(KEY_BACKSLASH): ("\\", "|"),
        UInt32(KEY_SEMICOLON): (";", ":"),
        UInt32(KEY_APOSTROPHE): ("'", "\""),
        UInt32(KEY_GRAVE): ("`", "~"),
        UInt32(KEY_COMMA): (",", "<"),
        UInt32(KEY_DOT): (".", ">"),
        UInt32(KEY_SLASH): ("/", "?"),
        UInt32(KEY_SPACE): (" ", " "),

        // Keypad digits, ignoring num lock — a keypad with num lock off sends
        // the navigation keys' codes instead, so anything arriving here is
        // already a digit.
        UInt32(KEY_KP0): ("0", "0"), UInt32(KEY_KP1): ("1", "1"),
        UInt32(KEY_KP2): ("2", "2"), UInt32(KEY_KP3): ("3", "3"),
        UInt32(KEY_KP4): ("4", "4"), UInt32(KEY_KP5): ("5", "5"),
        UInt32(KEY_KP6): ("6", "6"), UInt32(KEY_KP7): ("7", "7"),
        UInt32(KEY_KP8): ("8", "8"), UInt32(KEY_KP9): ("9", "9"),
        UInt32(KEY_KPDOT): (".", "."),
        UInt32(KEY_KPPLUS): ("+", "+"),
        UInt32(KEY_KPMINUS): ("-", "-"),
        UInt32(KEY_KPASTERISK): ("*", "*"),
        UInt32(KEY_KPSLASH): ("/", "/"),
    ]

    /// AppKit's characters for the keys that type none — the control
    /// characters of Return, Tab, Escape and Backspace, and the private-use
    /// function-key code points — as `Win32KeyMap` and `BrowserKeyMap`
    /// report them, so a delegate written against macOS behaves the same
    /// here.
    private static let named: [UInt32: String] = [
        UInt32(KEY_ENTER): "\r",
        UInt32(KEY_KPENTER): "\r",
        UInt32(KEY_TAB): "\t",
        UInt32(KEY_BACKSPACE): "\u{7F}",
        UInt32(KEY_ESC): "\u{1B}",
        UInt32(KEY_DELETE): "\u{F728}",
        UInt32(KEY_UP): "\u{F700}",
        UInt32(KEY_DOWN): "\u{F701}",
        UInt32(KEY_LEFT): "\u{F702}",
        UInt32(KEY_RIGHT): "\u{F703}",
        UInt32(KEY_HOME): "\u{F729}",
        UInt32(KEY_END): "\u{F72B}",
        UInt32(KEY_PAGEUP): "\u{F72C}",
        UInt32(KEY_PAGEDOWN): "\u{F72D}",
    ]

    /// evdev codes (`linux/input-event-codes.h`) to Mac virtual key codes.
    private static let codes: [UInt32: UInt16] = [
        UInt32(KEY_ESC): 0x35,
        UInt32(KEY_1): 0x12, UInt32(KEY_2): 0x13, UInt32(KEY_3): 0x14, UInt32(KEY_4): 0x15,
        UInt32(KEY_5): 0x17, UInt32(KEY_6): 0x16, UInt32(KEY_7): 0x1A, UInt32(KEY_8): 0x1C,
        UInt32(KEY_9): 0x19, UInt32(KEY_0): 0x1D,
        UInt32(KEY_MINUS): 0x1B, UInt32(KEY_EQUAL): 0x18,
        UInt32(KEY_BACKSPACE): 0x33, UInt32(KEY_TAB): 0x30,

        UInt32(KEY_Q): 0x0C, UInt32(KEY_W): 0x0D, UInt32(KEY_E): 0x0E, UInt32(KEY_R): 0x0F,
        UInt32(KEY_T): 0x11, UInt32(KEY_Y): 0x10, UInt32(KEY_U): 0x20, UInt32(KEY_I): 0x22,
        UInt32(KEY_O): 0x1F, UInt32(KEY_P): 0x23,
        UInt32(KEY_LEFTBRACE): 0x21, UInt32(KEY_RIGHTBRACE): 0x1E, UInt32(KEY_ENTER): 0x24,

        UInt32(KEY_A): 0x00, UInt32(KEY_S): 0x01, UInt32(KEY_D): 0x02, UInt32(KEY_F): 0x03,
        UInt32(KEY_G): 0x05, UInt32(KEY_H): 0x04, UInt32(KEY_J): 0x26, UInt32(KEY_K): 0x28,
        UInt32(KEY_L): 0x25,
        UInt32(KEY_SEMICOLON): 0x29, UInt32(KEY_APOSTROPHE): 0x27, UInt32(KEY_GRAVE): 0x32,
        UInt32(KEY_BACKSLASH): 0x2A,

        UInt32(KEY_Z): 0x06, UInt32(KEY_X): 0x07, UInt32(KEY_C): 0x08, UInt32(KEY_V): 0x09,
        UInt32(KEY_B): 0x0B, UInt32(KEY_N): 0x2D, UInt32(KEY_M): 0x2E,
        UInt32(KEY_COMMA): 0x2B, UInt32(KEY_DOT): 0x2F, UInt32(KEY_SLASH): 0x2C,
        UInt32(KEY_SPACE): 0x31,
        UInt32(KEY_102ND): 0x0A, // ISO \ (§ on a Mac)

        // Modifiers. The Super ("Windows") keys are Command, as on the other
        // platforms; Compose / Menu is the context-menu key.
        UInt32(KEY_LEFTSHIFT): 0x38, UInt32(KEY_RIGHTSHIFT): 0x3C,
        UInt32(KEY_LEFTCTRL): 0x3B, UInt32(KEY_RIGHTCTRL): 0x3E,
        UInt32(KEY_LEFTALT): 0x3A, UInt32(KEY_RIGHTALT): 0x3D,
        UInt32(KEY_LEFTMETA): 0x37, UInt32(KEY_RIGHTMETA): 0x36,
        UInt32(KEY_CAPSLOCK): 0x39, UInt32(KEY_FN): 0x3F,
        UInt32(KEY_COMPOSE): 0x6E,

        UInt32(KEY_F1): 0x7A, UInt32(KEY_F2): 0x78, UInt32(KEY_F3): 0x63, UInt32(KEY_F4): 0x76,
        UInt32(KEY_F5): 0x60, UInt32(KEY_F6): 0x61, UInt32(KEY_F7): 0x62, UInt32(KEY_F8): 0x64,
        UInt32(KEY_F9): 0x65, UInt32(KEY_F10): 0x6D, UInt32(KEY_F11): 0x67, UInt32(KEY_F12): 0x6F,
        UInt32(KEY_F13): 0x69, UInt32(KEY_F14): 0x6B, UInt32(KEY_F15): 0x71, UInt32(KEY_F16): 0x6A,
        UInt32(KEY_F17): 0x40, UInt32(KEY_F18): 0x4F, UInt32(KEY_F19): 0x50, UInt32(KEY_F20): 0x5A,

        // The navigation block. Insert is Help on a Mac keyboard.
        UInt32(KEY_INSERT): 0x72, UInt32(KEY_HELP): 0x72, UInt32(KEY_DELETE): 0x75,
        UInt32(KEY_HOME): 0x73, UInt32(KEY_END): 0x77,
        UInt32(KEY_PAGEUP): 0x74, UInt32(KEY_PAGEDOWN): 0x79,
        UInt32(KEY_LEFT): 0x7B, UInt32(KEY_RIGHT): 0x7C,
        UInt32(KEY_DOWN): 0x7D, UInt32(KEY_UP): 0x7E,

        // The keypad. Num Lock is Clear on a Mac keypad.
        UInt32(KEY_NUMLOCK): 0x47,
        UInt32(KEY_KP0): 0x52, UInt32(KEY_KP1): 0x53, UInt32(KEY_KP2): 0x54, UInt32(KEY_KP3): 0x55,
        UInt32(KEY_KP4): 0x56, UInt32(KEY_KP5): 0x57, UInt32(KEY_KP6): 0x58, UInt32(KEY_KP7): 0x59,
        UInt32(KEY_KP8): 0x5B, UInt32(KEY_KP9): 0x5C,
        UInt32(KEY_KPDOT): 0x41, UInt32(KEY_KPASTERISK): 0x43, UInt32(KEY_KPPLUS): 0x45,
        UInt32(KEY_KPSLASH): 0x4B, UInt32(KEY_KPENTER): 0x4C, UInt32(KEY_KPMINUS): 0x4E,
        UInt32(KEY_KPEQUAL): 0x51,

        // Japanese keyboards.
        UInt32(KEY_YEN): 0x5D, UInt32(KEY_RO): 0x5E, UInt32(KEY_KPJPCOMMA): 0x5F,

        UInt32(KEY_MUTE): 0x4A, UInt32(KEY_VOLUMEDOWN): 0x49, UInt32(KEY_VOLUMEUP): 0x48,
    ]
}
#endif
