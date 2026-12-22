// LanguageProject.h | JobsLanguageTools
// Created by Jobs on 2026年12月21日，星期一.
#pragma once
#include <cctype>
#include <functional>
#include <string>
#include <vector>

namespace JobsLanguage {
enum class Kind { rust, java, go, cpp, c, ruby, python };
using Kinds = unsigned;
constexpr Kinds Bit(Kind kind) { return 1u << static_cast<unsigned>(kind); }
struct Files {
    // 0 普通文件，1 真实目录，其他值均排除。
    std::function<int(const std::wstring&)> type;
    std::function<bool(const std::wstring&, std::vector<std::wstring>&)> entries;
    std::function<bool(const std::wstring&, std::string&)> read;
};

inline std::wstring Join(const std::wstring& root, const std::wstring& name) {
    return root + (root.empty() || root.back() == L'\\' ? L"" : L"\\") + name;
}

// 只分析有限的声明文本，避免正则回溯阻塞 Explorer。
inline std::string WithoutComments(const std::string& input, bool gradle) {
    std::string result;
    const auto offset = input.compare(0, 3, "\xef\xbb\xbf") == 0 ? 3u : 0u;
    for (size_t i = offset; i < input.size();) {
        if (!gradle && input.compare(i, 2, "#[") == 0) {
            const auto open = input.find_first_not_of('=', i+2);
            if (open != std::string::npos && input[open] == '[') {
                const auto end = "]" + input.substr(i+2, open-i-2) + "]";
                const auto close = input.find(end, open+1);
                if (close == std::string::npos) break;
                result += ' ';
                i = close + end.size();
                continue;
            }
        }
        if (gradle && input.compare(i, 2, "/*") == 0) {
            const auto close = input.find("*/", i+2);
            if (close == std::string::npos) break;
            result += ' ';
            i = close + 2;
        } else if (gradle ? input.compare(i, 2, "//") == 0 : input[i] == '#') {
            i = input.find('\n', i);
        } else if (input[i] == '"' || (gradle && input[i] == '\'')) {
            const auto quote = input[i++];
            result += quote;
            while (i < input.size()) {
                const auto c = input[i++];
                result += c;
                if (c == quote) break;
                if (c == '\\' && i < input.size()) result += input[i++];
            }
        } else result += input[i++];
    }
    return result;
}

inline bool IsJavaPlugin(const std::string& declaration) {
    return declaration == "java" || declaration == "java-library" || declaration == "application";
}

inline bool JavaGradle(const Files& files, const std::wstring& path) {
    std::string scripts;
    for (const auto* name : {L"build.gradle", L"build.gradle.kts"}) {
        const auto file = Join(path, name);
        if (files.type(file) != 0) continue;
        std::string text;
        if (!files.read(file, text)) return false;
        scripts += WithoutComments(text, true) + "\n";
    }
    if (scripts.empty() || scripts.find("com.android.") != std::string::npos ||
        scripts.find("libs.plugins.android.") != std::string::npos ||
        files.type(Join(path, L"src\\main\\AndroidManifest.xml")) == 0) return false;
    if (files.type(Join(path, L"src\\main\\java")) == 1) return true;

    const std::string stops = " \t\r\n;{}():";
    std::string previous, last;
    for (size_t i = 0; i < scripts.size();) {
        if (stops.find(scripts[i]) != std::string::npos) {
            if (scripts[i] == '{' || scripts[i] == '}' || scripts[i] == ';' || scripts[i] == '\n') last.clear();
            ++i;
            continue;
        }
        const auto quote = scripts[i];
        if (quote == '"' || quote == '\'' || quote == 96) {
            const auto end = scripts.find(quote, i+1);
            if (end == std::string::npos) break;
            const auto plugin = scripts.substr(i+1, end-i-1);
            if (IsJavaPlugin(plugin) && (last == "id" || (last == "plugin" && previous == "apply") ||
                (quote == 96 && last.empty()))) return true;
            i = end+1;
            last = "quoted";
        } else {
            const auto end = scripts.find_first_of(stops + "\"'", i);
            const auto token = scripts.substr(i, end-i);
            if (last.empty() && (token == "java" || token == "application")) {
                const auto next = scripts.find_first_not_of(" \r\t", end);
                if (next == std::string::npos || scripts[next] == '\n' || scripts[next] == ';' || scripts[next] == '}') return true;
            }
            previous = std::move(last);
            last = token;
            i = end;
        }
    }
    return false;
}

inline Kinds SourceKind(const std::string& suffix) {
    if (suffix == "c") return Bit(Kind::c);
    if (suffix == "cpp" || suffix == "cc" || suffix == "cxx") return Bit(Kind::cpp);
    return 0;
}

inline Kinds CMakeDeclarations(std::string content) {
    for (auto& c : content) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
    Kinds result = 0;
    for (size_t i = content.find('.'); i != std::string::npos; i = content.find('.', i+1)) {
        size_t end = i+1;
        while (end < content.size() && end-i <= 4 && !std::isspace(static_cast<unsigned char>(content[end])) &&
               content[end] != '"' && content[end] != ';' && content[end] != ')') ++end;
        if (end-i <= 4) result |= SourceKind(content.substr(i+1, end-i-1));
    }
    const std::string space = " \r\n\t";
    for (size_t pos = 0; pos < content.size();) {
        const auto open = content.find('(', pos);
        if (open == std::string::npos) break;
        const auto close = content.find(')', open+1);
        if (close == std::string::npos) break;
        const auto end = content.find_last_not_of(space, open == 0 ? 0 : open-1);
        pos = close+1;
        if (end == std::string::npos) continue;
        const auto begin = content.find_last_of(space + ")", end)+1;
        auto command = content.substr(begin, end+1-begin);
        bool skip = command == "project";
        if (!skip && command != "enable_language") continue;
        // project(C) 的首参只是工程名，不能据此判定语言。
        size_t i = open+1;
        while ((i = content.find_first_not_of(space, i)) < close) {
            if (content[i] == '"') {
                i = content.find('"', i+1);
                if (i >= close) break;
                ++i;
            } else {
                const auto stop = content.find_first_of(space + ")", i);
                auto token = content.substr(i, stop-i);
                if (!skip && token == "c") result |= Bit(Kind::c);
                if (!skip && token == "cxx") result |= Bit(Kind::cpp);
                skip = token == "description" || token == "homepage_url" || token == "version";
                i = stop;
                continue;
            }
            skip = false;
        }
    }
    return result;
}

inline Kinds CMake(const Files& files, const std::wstring& path) {
    const auto cmake = Join(path, L"CMakeLists.txt");
    if (files.type(cmake) != 0) return 0;
    std::string content;
    Kinds result = files.read(cmake, content) ? CMakeDeclarations(WithoutComments(content, false)) : 0;
    for (const auto& folder : {path, Join(path, L"src")}) {
        if (result == (Bit(Kind::c) | Bit(Kind::cpp))) break;
        std::vector<std::wstring> names;
        if (files.type(folder) != 1 || !files.entries(folder, names)) continue;
        for (const auto& name : names) {
            const auto dot = name.rfind(L'.');
            if (dot == std::wstring::npos || !dot || name.size()-dot > 4) continue;
            std::string suffix;
            for (size_t i = dot+1; i < name.size(); ++i) {
                if (name[i] > 127) { suffix.clear(); break; }
                suffix += static_cast<char>(std::tolower(static_cast<unsigned char>(name[i])));
            }
            const auto kind = SourceKind(suffix);
            if (kind && !(kind & result) && files.type(Join(folder, name)) == 0) result |= kind;
        }
    }
    return result;
}

inline Kinds Detect(const Files& files, const std::wstring& path, Kinds enabled) {
    if (path.empty() || !enabled || files.type(path) != 1) return 0;
    const auto file = [&](const wchar_t* name) { return files.type(Join(path, name)) == 0; };
    Kinds result = 0;
    if ((enabled & Bit(Kind::rust)) && file(L"Cargo.toml")) result |= Bit(Kind::rust);
    if ((enabled & Bit(Kind::java)) && (file(L"pom.xml") || JavaGradle(files, path))) result |= Bit(Kind::java);
    if ((enabled & Bit(Kind::go)) && file(L"go.mod")) result |= Bit(Kind::go);
    if (enabled & (Bit(Kind::c) | Bit(Kind::cpp))) result |= CMake(files, path);
    if ((enabled & Bit(Kind::ruby)) && (file(L"Gemfile") || file(L"Rakefile"))) result |= Bit(Kind::ruby);
    if ((enabled & Bit(Kind::python)) && (file(L"pyproject.toml") || file(L"setup.py") ||
        file(L"requirements.txt") || file(L"Pipfile"))) result |= Bit(Kind::python);
    return result & enabled;
}
}
