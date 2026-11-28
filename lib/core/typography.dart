import 'dart:io';
import 'dart:ui';

/// Literary / manuscript serif font family used for novel prose and book titles.
const inkFontFamily = 'Songti SC';
const inkFontFallback = ['SimSun', 'Noto Serif CJK SC', 'serif'];

/// Native system sans-serif UI font family for Apple-style desktop chrome.
String get inkUiFontFamily =>
    Platform.isWindows ? 'Microsoft YaHei UI' : 'PingFang SC';

List<String> get inkUiFontFallback => Platform.isWindows
    ? const ['Segoe UI', 'Microsoft YaHei UI', 'sans-serif']
    : const ['.AppleSystemUIFont', 'SF Pro Text', 'PingFang SC', 'sans-serif'];

/// Monospace font family for Markdown code spans and blocks.
String get inkMonoFontFamily => Platform.isWindows ? 'Consolas' : 'SF Mono';

List<String> get inkMonoFontFallback => Platform.isWindows
    ? const ['Cascadia Mono', 'Consolas', 'monospace']
    : const ['Menlo', 'Monaco', 'monospace'];

/// Tabular numerals for counters, statistics, and pagination.
const inkTabularFigures = [FontFeature.tabularFigures()];
