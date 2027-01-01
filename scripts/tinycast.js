#!/usr/bin/osascript -l JavaScript
// Tinycast's settings file cannot hold custom commands or its own on switch,
// so write them in the format Tinycast stores in its preferences (0.23.0).
ObjC.import('AppKit');

const BUNDLE_ID = 'com.abueammar.tinycast';
const HYPER = 256 + 512 + 2048 + 4096; // Carbon Cmd + Shift + Option + Ctrl
const ESCAPE = 53;

const COMMANDS = [
  {
    // Tinycast ties the shortcut to this id, so keep it when editing.
    id: '9776FCC6-1501-4F43-8D9A-37EE68ED3A91',
    name: 'Toggle Caps Lock',
    command: '~/.local/bin/toggle-caps-lock',
    isEnabled: true,
    shortcut: { carbonKeyCode: ESCAPE, carbonModifiers: HYPER },
  },
];

function readCommands(defaults) {
  const data = defaults.dataForKey('customCommands');
  if (data.isNil()) return [];
  const text = $.NSString.alloc.initWithDataEncoding(data, $.NSUTF8StringEncoding);
  return JSON.parse(text.js);
}

function run(argv) {
  const domain = argv[0] || BUNDLE_ID;
  const defaults = $.NSUserDefaults.alloc.initWithSuiteName(domain);
  const commands = readCommands(defaults);
  const bound = new Set(ObjC.deepUnwrap(defaults.stringArrayForKey('boundCustomCommandIDs')) || []);
  let changed = !defaults.boolForKey('settingsFileEnabled');

  for (const { shortcut, ...wanted } of COMMANDS) {
    const index = commands.findIndex((c) => c.id.toUpperCase() === wanted.id);
    const current = index < 0 ? {} : commands[index];
    const merged = { ...current, ...wanted };
    if (Object.keys(wanted).some((key) => current[key] !== wanted[key])) changed = true;
    if (index < 0) commands.push(merged);
    else commands[index] = merged;

    const id = wanted.id.toLowerCase();
    const key = `hotkey.customCommand.${id}`;
    const stored = defaults.stringForKey(key);
    const combo = stored.isNil() ? {} : (JSON.parse(stored.js).combo || {})._0 || {};
    if (combo.carbonKeyCode !== shortcut.carbonKeyCode || combo.carbonModifiers !== shortcut.carbonModifiers) {
      defaults.setObjectForKey($(JSON.stringify({ combo: { _0: shortcut } })), key);
      changed = true;
    }
    if (!bound.has(id)) changed = true;
    bound.add(id);
  }

  if (!changed) return 'Tinycast commands are already set up.';

  const json = $(JSON.stringify(commands)).dataUsingEncoding($.NSUTF8StringEncoding);
  defaults.setObjectForKey(json, 'customCommands');
  defaults.setObjectForKey($([...bound].sort()), 'boundCustomCommandIDs');
  defaults.setBoolForKey(true, 'settingsFileEnabled');

  const running = $.NSRunningApplication.runningApplicationsWithBundleIdentifier(BUNDLE_ID).count > 0;
  return running
    ? 'Tinycast commands set up. Quit and reopen Tinycast to load them.'
    : 'Tinycast commands set up.';
}
