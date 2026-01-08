//
//  main.swift
//  Jotter
//
//  Created by José Duarte on 29/12/2024.
//

// Bless Sarunw
// https://sarunw.com/posts/how-to-create-macos-app-without-storyboard/

import Cocoa

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate

_ = NSApplicationMain(CommandLine.argc, CommandLine.unsafeArgv)
