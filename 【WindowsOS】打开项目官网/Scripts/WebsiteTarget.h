// WebsiteTarget.h | JobsProjectWebsite
// Created by Jobs on 2026年12月28日，星期一.
#pragma once
#include <cstdint>
#include <string>

namespace JobsProjectWebsite {
struct Target {
    std::wstring path;
    std::uint32_t volume = 0;
    std::uint64_t index = 0;

    bool Matches(const Target& other) const {
        return !path.empty() && path == other.path && volume == other.volume && index == other.index;
    }
};

// Only check the two direct directories. Homepage and Git checks belong to the action.
template<class DirectoryCheck, class DirectoryProbe>
Target DirectWebsite(const std::wstring& folder, DirectoryCheck isDirectory, DirectoryProbe snapshot) {
    if (folder.empty() || !isDirectory(folder)) return {};
    const auto root = folder + (folder.back() == L'\\' ? L"" : L"\\");
    auto hidden = snapshot(root + L".官网");
    return hidden.path.empty() ? snapshot(root + L"官网") : hidden;
}
}
