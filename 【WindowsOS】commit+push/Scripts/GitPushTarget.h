// GitPushTarget.h | JobsGitEmptyCommitPusher
// Created by Jobs on 2026年12月21日，星期一.
#pragma once
#include <cstdint>
#include <string>
#include "GitRepository.h"

namespace JobsGitEmptyCommitPusher {
struct Target {
    std::wstring path;
    std::uint32_t volume = 0;
    std::uint64_t index = 0;

    bool Matches(const Target& other) const {
        return !path.empty() && path == other.path && volume == other.volume && index == other.index;
    }
};

template<class FolderProbe>
Target Candidate(const std::wstring& folder, FolderProbe snapshot, const JobsGit::Files& files) {
    if (folder.empty() || files.kind(folder) != 1) return {};
    for (auto path = folder; !path.empty(); path = JobsGit::Parent(path)) {
        if (JobsGit::IsGitName(path.substr(path.find_last_of(L"\\/") + 1))) return {};
        if (files.kind(JobsGit::Join(path, L".git")) == -1) continue;
        if (!JobsGit::WorkingTreeRoot(files, path)) return {};
        return snapshot(path);
    }
    return {};
}
}
