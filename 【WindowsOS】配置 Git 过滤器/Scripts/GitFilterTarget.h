// GitFilterTarget.h | JobsGitFilter
// Created by Jobs on 2026年12月21日，星期一.
#pragma once
#include <cstdint>
#include <string>
#include "ShortcutTarget.h"

namespace JobsGitFilter {
struct Target {
    std::wstring path;
    std::uint32_t volume = 0;
    std::uint64_t index = 0;

    bool Matches(const Target& other) const {
        return !path.empty() && path == other.path && volume == other.volume && index == other.index;
    }
};

// 排除 Git 元数据目录及其子目录。
inline bool InsideGitMetadata(const std::wstring& path) {
    size_t start = 0;
    while (start < path.size()) {
        const auto end = path.find_first_of(L"\\/", start);
        if (JobsShortcutTarget::SamePath(path.substr(start, end - start), L".git")) return true;
        if (end == std::wstring::npos) break;
        start = end + 1;
    }
    return false;
}

// 尚未建仓的目录和已有工作树都可以配置，具体模式由运行时复核。
template<class FolderProbe>
Target Candidate(const std::wstring& folder, FolderProbe snapshot) {
    if (folder.empty() || InsideGitMetadata(folder)) return {};
    return snapshot(folder);
}
}
