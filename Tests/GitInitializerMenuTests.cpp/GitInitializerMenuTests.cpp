// GitInitializerMenuTests.cpp | WindowsOS@Extension
// Created by Jobs on 2026年12月21日，星期一.
#include <iostream>
#include <map>
#include "../../【WindowsOS】新建Git本地仓并同步/Scripts/GitInitTarget.h"

int main() {
    using JobsGitInitializer::Candidate;
    using JobsGitInitializer::Target;
    const std::wstring directory = L"C:\\work\\项目 A";
    const auto marker = directory + L"\\.git";
    std::map<std::wstring, Target> folders = {{directory, {directory, 1, 2}}};
    std::map<std::wstring, std::string> entries = {
        {L"C:\\work\\.git", "parent"}, {directory + L"\\child\\.git", "child"}
    };
    auto snapshot = [&](const std::wstring& path) {
        const auto found = folders.find(path);
        return found == folders.end() ? Target{} : found->second;
    };
    size_t probes = 0;
    auto missing = [&](const std::wstring& path) {
        ++probes;
        return path == marker && !entries.count(path);
    };
    int checks = 0, failures = 0;
    auto expect = [&](bool condition, const std::string& name) {
        ++checks;
        if (!condition) {
            ++failures;
            std::cerr << "FAIL " << name << '\n';
        }
    };
    expect(Candidate(L"", snapshot, missing).path.empty(), "no selection");
    expect(Candidate(L"C:\\work\\file.txt", snapshot, missing).path.empty(), "not a folder");
    for (const std::wstring& path : {marker, directory + L"\\.GiT\\objects", directory + L"/.git/refs"}) {
        folders[path] = {path, 1, 3};
        expect(Candidate(path, snapshot, missing).path.empty(), "Git metadata directory");
    }
    expect(!JobsGitInitializer::InsideGitMetadata(directory + L"\\.github\\app.git"), "literal component only");
    expect(probes == 0, "no probe for invalid selections");
    auto shown = Candidate(directory, snapshot, missing);
    expect(shown.path == directory && probes == 1, "single direct child only");
    expect(shown.Matches(Candidate(directory, snapshot, missing)), "unchanged folder");
    for (const auto& type : {"file", "directory", "link", "unknown"}) {
        entries[marker] = type;
        const auto changed = Candidate(directory, snapshot, missing);
        expect(changed.path.empty() && !shown.Matches(changed), type);
    }
    entries.erase(marker);
    folders[directory].index++;
    expect(!shown.Matches(Candidate(directory, snapshot, missing)), "replaced directory");
    folders[directory] = {directory, 3, 2};
    expect(!shown.Matches(Candidate(directory, snapshot, missing)), "changed volume");
    folders.clear();
    expect(!shown.Matches(Candidate(directory, snapshot, missing)), "removed directory");
    std::cout << checks << " checks, " << failures << " failures\n";
    return failures != 0;
}
