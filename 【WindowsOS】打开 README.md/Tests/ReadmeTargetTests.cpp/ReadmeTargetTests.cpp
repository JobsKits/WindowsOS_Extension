// ReadmeTargetTests.cpp | JobsReadmeOpener
// Created by Jobs on 2026年12月15日，星期二.
#include "../../Scripts/ReadmeTarget.h"
#include <cassert>
#include <iostream>
#include <vector>

int main() {
    using namespace JobsReadmeOpener;
    const std::wstring folder = L"D:\\示例 [work] & 1%";
    const Target first{folder + L"\\README.md", 8, 0x100000001ULL};
    std::vector<std::wstring> probes;
    auto directory = [&](const std::wstring& path) { return path == folder || path == folder + L"\\"; };
    auto snapshot = [&](const std::wstring& path) {
        probes.push_back(path);
        return path == first.path ? first : Target{};
    };
    assert(DirectReadme(L"", directory, snapshot).path.empty());
    assert(DirectReadme(first.path, directory, snapshot).path.empty());
    assert(probes.empty());
    auto chosen = DirectReadme(folder, directory, snapshot);
    assert(chosen.Matches(first));
    assert(DirectReadme(folder + L"\\", directory, snapshot).Matches(first));
    assert(probes.size() == 2 && probes[0] == first.path && probes[1] == first.path);
    auto missing = DirectReadme(folder, directory, [&](const std::wstring& path) {
        probes.push_back(path);
        return Target{};
    });
    assert(probes.size() == 3 && probes.back() == first.path);
    assert(!chosen.Matches(missing));
    assert(!missing.Matches(missing));
    assert(!chosen.Matches({folder + L"\\docs\\README.md", first.volume, first.index}));
    assert(!chosen.Matches({first.path, first.volume + 1, first.index}));
    assert(!chosen.Matches({first.path, first.volume, 1}));
    std::cout << "PASS: ReadmeTargetTests (12 assertions)\n";
}
