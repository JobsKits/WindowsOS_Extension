// ReadmeTarget.h | JobsReadmeOpener
// Created by Jobs on 2026年12月15日，星期二.
#pragma once
#include <cstdint>
#include <string>

namespace JobsReadmeOpener {
struct Target {
    std::wstring path;
    std::uint32_t volume = 0;
    std::uint64_t index = 0;

    bool Matches(const Target& other) const {
        return !path.empty() && path == other.path && volume == other.volume && index == other.index;
    }
};

// Probe two literal paths only. No enumeration or parent search.
template<class DirectoryCheck, class FileProbe>
Target DirectReadme(const std::wstring& folder, DirectoryCheck isDirectory, FileProbe snapshot) {
    if (folder.empty() || !isDirectory(folder)) return {};
    return snapshot(folder + (folder.back() == L'\\' ? L"README.md" : L"\\README.md"));
}
}
