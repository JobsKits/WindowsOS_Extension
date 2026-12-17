// FrontendProject.h | JobsFrontendTools
// Created by Jobs on 2026年11月28日，星期六.
#pragma once

#include <functional>
#include <string>
#include <vector>
#include "FlutterProject.h"

namespace JobsFrontend {
enum class Kind { None, RN, Android, Harmony, Web, UniApp };
struct Files {
    std::function<int(const std::wstring&)> kind;
    std::function<bool(const std::wstring&, std::vector<std::wstring>&)> entries;
    std::function<bool(const std::wstring&, std::string&)> read;
};

inline std::wstring Join(const std::wstring& root, const std::wstring& name) {
    if (!root.empty() && root.back() == L'\\') return root + name;
    return root + L'\\' + name;
}

struct Dependencies {
    bool rn = false;
    bool uniapp = false;
    bool web = false;

    void Add(const std::string& name) {
        if (name == "react-native" || name == "expo") rn = true;
        if (name == "@dcloudio/uni-app") uniapp = true;
        for (const auto& framework : {"vite", "vue", "react-dom", "next", "nuxt", "nuxt3",
                 "@angular/core", "svelte", "@sveltejs/kit", "astro", "solid-js",
                 "@vue/cli-service", "webpack-dev-server", "parcel", "@remix-run/react", "react-scripts",
                 "preact", "@builder.io/qwik", "@vitejs/plugin-react"}) {
            if (name == framework) web = true;
        }
    }
};

// Only direct dependency names matter. Read JSON tokens without running a project tool inside Explorer.
class PackageJson {
    const std::string& source;
    size_t offset = 0;

    char Peek() {
        offset = source.find_first_not_of(" \r\n\t", offset);
        if (offset == std::string::npos) offset = source.size();
        return offset < source.size() ? source[offset] : '\0';
    }

    bool Take(char expected) {
        if (offset >= source.size() || Peek() != expected) return false;
        ++offset;
        return true;
    }

    bool ReadString(std::string& value) {
        if (!Take('"')) return false;
        value.clear();
        while (offset < source.size()) {
            char character = source[offset++];
            if (character == '"') return true;
            if (static_cast<unsigned char>(character) < 0x20) return false;
            if (character == '\\') {
                if (offset == source.size()) return false;
                character = source[offset++];
                if (character == 'u') {
                    unsigned code = 0;
                    for (unsigned index = 0; index < 4; ++index) {
                        if (offset == source.size()) return false;
                        char digit = source[offset++];
                        if (digit >= 'A' && digit <= 'F') digit += 'a' - 'A';
                        if (digit >= '0' && digit <= '9') code = code * 16 + digit - '0';
                        else if (digit >= 'a' && digit <= 'f') code = code * 16 + digit - 'a' + 10;
                        else return false;
                    }
                    character = code <= 0x7f ? static_cast<char>(code) : '\x01';
                } else if (std::string("\"\\/bfnrt").find(character) == std::string::npos) return false;
                else if (character != '"' && character != '\\' && character != '/') character = '\x01';
            }
            value += character;
        }
        return false;
    }

    bool Digits() {
        const size_t start = offset;
        while (offset < source.size() && source[offset] >= '0' && source[offset] <= '9') ++offset;
        return start < offset;
    }

    bool Number() {
        if (source[offset] == '-') ++offset;
        if (offset < source.size() && source[offset] == '0') ++offset;
        else if (!Digits()) return false;
        if (offset < source.size() && source[offset] == '.') {
            ++offset;
            if (!Digits()) return false;
        }
        if (offset < source.size() && (source[offset] == 'e' || source[offset] == 'E')) {
            ++offset;
            if (offset < source.size() && (source[offset] == '+' || source[offset] == '-')) ++offset;
            return Digits();
        }
        return true;
    }

    bool Value(unsigned depth) {
        if (depth > 48) return false;
        switch (Peek()) {
            case '{': return Object(depth + 1, nullptr);
            case '[':
                ++offset;
                if (Take(']')) return true;
                do { if (!Value(depth + 1)) return false; } while (Take(','));
                return Take(']');
            case '"': {
                std::string unused;
                return ReadString(unused);
            }
            case 't': return Literal("true");
            case 'f': return Literal("false");
            case 'n': return Literal("null");
            case '\0': return false;
            default: return Number();
        }
    }

    bool Literal(const std::string& token) {
        if (source.compare(offset, token.size(), token) != 0) return false;
        offset += token.size();
        return true;
    }

    bool Object(unsigned depth, Dependencies* dependencies) {
        if (!Take('{')) return false;
        if (Take('}')) return true;
        do {
            std::string key;
            if (!ReadString(key) || !Take(':')) return false;
            if (dependencies && depth == 0 && Peek() == '{' &&
                (key == "dependencies" || key == "devDependencies" ||
                 key == "peerDependencies" || key == "optionalDependencies")) {
                if (!Object(depth + 1, dependencies)) return false;
            } else {
                if (dependencies && depth == 1 && Peek() == '"') dependencies->Add(key);
                if (!Value(depth)) return false;
            }
        } while (Take(','));
        return Take('}');
    }

public:
    explicit PackageJson(const std::string& input) : source(input) {
        if (source.compare(0, 3, "\xEF\xBB\xBF") == 0) offset = 3;
    }
    Dependencies Read() {
        Dependencies dependencies;
        if (Object(0, &dependencies) && Peek() == '\0' && offset == source.size()) return dependencies;
        return {};
    }
};

inline bool AndroidPlugin(const std::string& text) {
    // Read Gradle's quoted plugin IDs without treating comments as an Android project marker.
    size_t index = 0;
    while (index < text.size()) {
        const char current = text[index++];
        if (current == '/' && index < text.size() && text[index] == '/') {
            const auto end = text.find('\n', index + 1);
            if (end == std::string::npos) return false;
            index = end + 1;
        } else if (current == '/' && index < text.size() && text[index] == '*') {
            const auto end = text.find("*/", index + 1);
            if (end == std::string::npos) return false;
            index = end + 2;
        } else if (current == '\'' || current == '"') {
            const size_t start = index;
            while (index < text.size() && text[index] != current) {
                if (text[index] == '\\' && index + 1 < text.size()) ++index;
                ++index;
            }
            if (index == text.size()) return false;
            const std::string token = text.substr(start, index++ - start);
            if (token == "com.android.application" || token == "com.android.library" ||
                token == "com.android.dynamic-feature" || token == "com.android.test" ||
                token.find("com.android.tools.build:gradle:") == 0) return true;
        }
    }
    return false;
}

inline bool IsAndroid(const Files& files, const std::wstring& root) {
    bool foundGradle = false;
    for (const auto marker : {L"settings.gradle", L"settings.gradle.kts", L"build.gradle", L"build.gradle.kts"}) {
        const auto path = Join(root, marker);
        if (files.kind(path) != 0) continue;
        foundGradle = true;
        std::string text;
        if (files.read(path, text) && AndroidPlugin(text)) return true;
    }
    if (!foundGradle) return false;
    if (files.kind(Join(root, L"src\\main\\AndroidManifest.xml")) == 0) return true;
    std::vector<std::wstring> entries;
    if (!files.entries(root, entries)) return false;
    for (const auto& entry : entries) {
        if (entry.empty() || entry.front() == L'.' || entry == L"node_modules" ||
            entry == L"build" || entry == L"Pods" || entry == L"DerivedData") continue;
        const auto path = Join(root, entry);
        if (files.kind(path) == 1 && files.kind(Join(path, L"src\\main\\AndroidManifest.xml")) == 0) return true;
    }
    return false;
}

inline bool IsFlutter(const std::string& metadata) {
    if (JobsFlutter::IsFlutterPubspec(metadata)) return true;
    std::istringstream lines(metadata);
    std::string line;
    while (std::getline(lines, line)) {
        if (line.compare(0, 3, "\xEF\xBB\xBF") == 0) line.erase(0, 3);
        const auto field = JobsFlutter::WithoutComment(line);
        const auto separator = field.find(':');
        if (separator == std::string::npos) continue;
        const auto key = JobsFlutter::Atom(field.substr(0, separator));
        const auto value = JobsFlutter::Atom(field.substr(separator + 1));
        if (key == "uses-material-design" || (key == "sdk" && value == "flutter")) return true;
        if (key == "flutter" && !field.empty() && field.front() != ' ' && field.front() != '\t') return true;
    }
    return false;
}

inline Kind Detect(const Files& files, const std::wstring& root) {
    if (root.empty() || files.kind(root) != 1) return Kind::None;
    std::string metadata;
    const auto flutter = Join(root, L"pubspec.yaml");
    if (files.kind(flutter) == 0 && files.read(flutter, metadata) && IsFlutter(metadata)) {
        return Kind::None;
    }
    Dependencies dependencies;
    const auto package = Join(root, L"package.json");
    if (files.kind(package) == 0 && files.read(package, metadata)) dependencies = PackageJson(metadata).Read();
    const auto uniappFiles = [&](const std::wstring& folder) {
        return files.kind(Join(folder, L"manifest.json")) == 0 && files.kind(Join(folder, L"pages.json")) == 0;
    };
    if (dependencies.uniapp || uniappFiles(root) || uniappFiles(Join(root, L"src"))) return Kind::UniApp;
    if (dependencies.rn) return Kind::RN;
    if (files.kind(Join(root, L"build-profile.json5")) == 0 && files.kind(Join(root, L"oh-package.json5")) == 0) {
        return Kind::Harmony;
    }
    if (IsAndroid(files, root)) return Kind::Android;
    if (dependencies.web || files.kind(Join(root, L"index.html")) == 0 ||
        files.kind(Join(root, L"angular.json")) == 0) return Kind::Web;
    for (const auto tool : {L"vite", L"next", L"nuxt", L"svelte", L"astro", L"remix"}) {
        for (const auto extension : {L".js", L".ts", L".mjs", L".mts", L".cjs", L".cts"}) {
            if (files.kind(Join(root, std::wstring(tool) + L".config" + extension)) == 0) return Kind::Web;
        }
    }
    return Kind::None;
}
}
