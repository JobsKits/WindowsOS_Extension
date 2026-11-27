// ShortcutTargetNativeTests.cpp | WindowsOS@Extension
// Created by Jobs on 2026年11月24日，星期二.

#include <iostream>
#include <string>
#include <unordered_map>

#ifdef _WIN32
#include <filesystem>
#include <fstream>
#include <iterator>
#include <memory>
#include <stdexcept>
#include <system_error>
#include <vector>
#endif

#include "../../Infrastructure/ShortcutTarget.h"

namespace {

int RunChainTests() {
    const std::wstring folder = L"C:\\ordinary-directory.lnk";
    std::unordered_map<std::wstring, std::wstring> links {
        {L"C:\\file.LNK", L"C:\\target.txt"},
        {L"C:\\folder.lnk", folder},
        {L"C:\\outer.lnk", L"C:\\file.LNK"},
        {L"C:\\first.lnk", L"C:\\second.lnk"},
        {L"C:\\second.lnk", L"c:\\FIRST.LNK"},
        {L"C:\\self.lnk", L"C:\\self.lnk"},
    };
    for (size_t index = 1; index <= JobsShortcutTarget::MaximumHops + 1; ++index) {
        const std::wstring source = L"C:\\hop" + std::to_wstring(index) + L".lnk";
        links[source] = index == 1 ? L"C:\\target.txt" :
            L"C:\\hop" + std::to_wstring(index - 1) + L".lnk";
    }

    size_t assertions = 0;
    size_t failures = 0;
    size_t reads = 0;
    auto isDirectory = [&](const std::wstring& path) { return path == folder; };
    auto read = [&](const std::wstring& path) {
        ++reads;
        const auto found = links.find(path);
        return found == links.end() ? std::wstring() : found->second;
    };
    auto verify = [&](std::wstring path, const std::wstring& expected, size_t expectedReads,
                      const char* description) {
        reads = 0;
        ++assertions;
        const bool success = JobsShortcutTarget::ResolveWith(path, isDirectory, read);
        if (success != !expected.empty() || path != expected || reads != expectedReads) {
            ++failures;
            std::cerr << "FAIL: " << description << '\n';
        }
    };

    verify(L"C:\\target.txt", L"C:\\target.txt", 0, "direct file");
    verify(folder, folder, 0, "directory with .lnk extension");
    verify(L"C:\\ordinary.url", L"C:\\ordinary.url", 0, ".url left unchanged");
    verify(L"C:\\file.LNK", L"C:\\target.txt", 1, "upper-case .LNK");
    verify(L"C:\\folder.lnk", folder, 1, "link to directory with .lnk extension");
    verify(L"C:\\outer.lnk", L"C:\\target.txt", 2, "two-hop chain");
    verify(L"C:\\missing.lnk", L"", 1, "missing target");
    verify(L"C:\\first.lnk", L"", 2, "case-insensitive cycle");
    verify(L"C:\\self.lnk", L"", 1, "self-reference");
    const std::wstring lastHop = L"C:\\hop" + std::to_wstring(JobsShortcutTarget::MaximumHops) + L".lnk";
    const std::wstring excessiveHop = L"C:\\hop" + std::to_wstring(JobsShortcutTarget::MaximumHops + 1) + L".lnk";
    verify(lastHop, L"C:\\target.txt", JobsShortcutTarget::MaximumHops, "chain at limit");
    verify(excessiveHop, L"", JobsShortcutTarget::MaximumHops, "chain exceeding limit");
    verify(L"", L"", 0, "empty input");
    std::cout << assertions << " chain checks, " << failures << " failures\n";
    return failures != 0;
}
}

#ifdef _WIN32
namespace fs = std::filesystem;

namespace {

void CheckHr(HRESULT result, const char* description) {
    if (FAILED(result)) {
        std::cerr << description << " failed with HRESULT " << std::hex
                  << static_cast<unsigned long>(result) << '\n';
        throw std::runtime_error(description);
    }
}

class FixtureDirectory {
public:
    FixtureDirectory() {
        GUID id {};
        CheckHr(CoCreateGuid(&id), "CoCreateGuid");
        wchar_t name[39] {};
        if (!StringFromGUID2(id, name, static_cast<int>(sizeof(name) / sizeof(name[0])))) {
            throw std::runtime_error("cannot format temporary fixture identifier");
        }
        path = fs::temp_directory_path() / (std::wstring(L"JobsShortcuts-") + name);
        if (!fs::create_directory(path)) {
            throw std::runtime_error("cannot create a fresh fixture directory");
        }
    }

    ~FixtureDirectory() {
        std::error_code error;
        fs::remove_all(path, error);
        if (error) {
            std::wcerr << L"Fixture cleanup failed: " << path.c_str() << L'\n';
        }
    }

    fs::path path;
};

void WriteText(const fs::path& file) {
    std::ofstream output(file, std::ios::binary);
    output.exceptions(std::ios::failbit | std::ios::badbit);
    output << "temporary file containing fixture text";
}

std::vector<char> ReadBytes(const fs::path& file) {
    std::ifstream input(file, std::ios::binary);
    if (!input) {
        throw std::runtime_error("cannot reopen fixture file");
    }
    return {std::istreambuf_iterator<char>(input), std::istreambuf_iterator<char>()};
}

struct ReleaseInterface {
    void operator()(IUnknown* value) const {
        value->Release();
    }
};

std::unique_ptr<IShellLinkW, ReleaseInterface> NewLink() {
    IShellLinkW* link = nullptr;
    CheckHr(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                             IID_PPV_ARGS(&link)), "CoCreateInstance(ShellLink)");
    return std::unique_ptr<IShellLinkW, ReleaseInterface>(link);
}

std::unique_ptr<IPersistFile, ReleaseInterface> PersistFile(IShellLinkW* link) {
    IPersistFile* file = nullptr;
    CheckHr(link->QueryInterface(IID_PPV_ARGS(&file)), "query IPersistFile");
    return std::unique_ptr<IPersistFile, ReleaseInterface>(file);
}

void SaveLink(IShellLinkW* link, const fs::path& file) {
    CheckHr(PersistFile(link)->Save(file.c_str(), TRUE), "save Shell Link");
}

void WriteLink(const fs::path& file, const fs::path& target, const fs::path& workingDirectory) {
    auto link = NewLink();
    CheckHr(link->SetPath(target.c_str()), "set link target");
    CheckHr(link->SetWorkingDirectory(workingDirectory.c_str()), "set link working directory");
    CheckHr(link->SetArguments(L"--fixture-only ignored argument"), "set link arguments");
    SaveLink(link.get(), file);
}

std::wstring StoredImmediateTarget(const fs::path& file) {
    auto link = NewLink();
    CheckHr(PersistFile(link.get())->Load(file.c_str(), STGM_READ), "load saved fixture link");
    PIDLIST_ABSOLUTE id = nullptr;
    HRESULT result = link->GetIDList(&id);
    wchar_t path[32768] {};
    bool hasPath = SUCCEEDED(result) && id != nullptr &&
                   SHGetPathFromIDListEx(id, path, static_cast<DWORD>(std::size(path)), GPFIDL_DEFAULT);
    CoTaskMemFree(id);
    if (hasPath) {
        return path;
    }
    result = link->GetPath(path, static_cast<int>(std::size(path)), nullptr, SLGP_RAWPATH);
    return SUCCEEDED(result) ? path : L"";
}

void WriteNonFilesystemLink(const fs::path& file) {
    auto link = NewLink();
    PIDLIST_ABSOLUTE id = nullptr;
    CheckHr(SHParseDisplayName(L"::{20D04FE0-3AEA-1069-A2D8-08002B30309D}", nullptr,
                               &id, 0, nullptr), "parse This PC namespace item");
    HRESULT result = link->SetIDList(id);
    CoTaskMemFree(id);
    CheckHr(result, "set namespace target");
    SaveLink(link.get(), file);
}

bool SamePath(const std::wstring& actual, const fs::path& expected) {
    if (CompareStringOrdinal(actual.c_str(), -1, expected.c_str(), -1, TRUE) == CSTR_EQUAL) {
        return true;
    }
    std::error_code error;
    return !actual.empty() && fs::equivalent(fs::path(actual), expected, error) && !error;
}

class Assertions {
public:
    void Check(bool condition, const char* description) {
        ++count;
        if (!condition) {
            ++failures;
            std::cerr << "FAIL: " << description << '\n';
        }
    }

    void ResolvesTo(const fs::path& source, const fs::path& target, const char* description) {
        std::wstring selected = source.native();
        Check(JobsShortcutTarget::Resolve(selected) && SamePath(selected, target), description);
    }

    void Rejects(const fs::path& source, const char* description) {
        std::wstring selected = source.native();
        Check(!JobsShortcutTarget::Resolve(selected) && selected.empty(), description);
    }

    int count = 0;
    int failures = 0;
};

int RunTests() {
    FixtureDirectory fixture;
    const auto root = fixture.path;
    const auto dir = root / L"\u6587\u4ef6\u5939 (folder) ! &";
    const auto file = dir / L"\u76ee\u6807 data ! &.txt";
    fs::create_directory(dir);
    WriteText(file);

    const auto fileLink = root / L"file shortcut.LNK";
    const auto folderLink = root / L"folder shortcut.lnk";
    const auto chained = root / L"chain.lnk";
    const auto temporaryFileLink = root / L"new file shortcut.lnk";
    WriteText(fileLink);
    WriteLink(chained, fileLink, root);
    WriteLink(temporaryFileLink, file, root);
    CheckHr(MoveFileExW(temporaryFileLink.c_str(), fileLink.c_str(), MOVEFILE_REPLACE_EXISTING) ?
            S_OK : HRESULT_FROM_WIN32(GetLastError()), "install intermediate chain fixture");
    WriteLink(folderLink, dir, root);

    const auto corrupt = root / L"corrupt.lnk";
    const auto ordinaryUrl = root / L"ordinary.url";
    const auto directoryEndingLnk = root / L"ordinary directory.lnk";
    const auto brokenTarget = root / L"discarded original.txt";
    const auto broken = root / L"broken.lnk";
    const auto shellNamespace = root / L"namespace.lnk";
    WriteText(corrupt);
    WriteText(ordinaryUrl);
    fs::create_directory(directoryEndingLnk);
    WriteText(brokenTarget);
    WriteLink(broken, brokenTarget, root);
    fs::remove(brokenTarget);
    WriteNonFilesystemLink(shellNamespace);

    const auto first = root / L"cycle first.lnk";
    const auto second = root / L"cycle second.lnk";
    const auto temporaryFirst = root / L"new first.lnk";
    const auto temporarySecond = root / L"new second.lnk";
    WriteText(first);
    WriteText(second);
    WriteLink(temporaryFirst, second, root);
    WriteLink(temporarySecond, first, root);
    CheckHr(MoveFileExW(temporaryFirst.c_str(), first.c_str(), MOVEFILE_REPLACE_EXISTING) ?
            S_OK : HRESULT_FROM_WIN32(GetLastError()), "install first cycle fixture");
    CheckHr(MoveFileExW(temporarySecond.c_str(), second.c_str(), MOVEFILE_REPLACE_EXISTING) ?
            S_OK : HRESULT_FROM_WIN32(GetLastError()), "install second cycle fixture");

    Assertions assertions;
    assertions.Check(SamePath(StoredImmediateTarget(chained), fileLink),
                     "chain fixture stores the intermediate link as its direct target");
    assertions.Check(SamePath(StoredImmediateTarget(first), second) &&
                     SamePath(StoredImmediateTarget(second), first),
                     "cycle fixture contains two mutually pointing links");
    const auto linkBefore = ReadBytes(fileLink);
    const auto fileBefore = ReadBytes(file);
    assertions.ResolvesTo(file, file, "direct file is unchanged");
    assertions.ResolvesTo(dir, dir, "direct folder is unchanged");
    assertions.ResolvesTo(ordinaryUrl, ordinaryUrl, ".url is outside the .lnk resolver");
    assertions.ResolvesTo(directoryEndingLnk, directoryEndingLnk, "folder ending in .lnk is a folder");
    assertions.ResolvesTo(fileLink, file, "upper-case .LNK resolves to Unicode file");
    assertions.ResolvesTo(folderLink, dir, "folder shortcut ignores its working directory and arguments");
    assertions.ResolvesTo(chained, file, "chain resolves through to its final file");
    assertions.Rejects(corrupt, "corrupt shortcut is rejected and its path cleared");
    assertions.Rejects(broken, "missing target is rejected and its path cleared");
    assertions.Rejects(shellNamespace, "namespace shortcut is rejected and its path cleared");
    assertions.Rejects(first, "cyclic shortcut is rejected and its path cleared");
    assertions.Check(ReadBytes(fileLink) == linkBefore && ReadBytes(file) == fileBefore,
                     "resolution leaves shortcut contents and target contents untouched");

    std::cout << assertions.count << " checks, " << assertions.failures << " failures\n";
    return assertions.failures != 0;
}
}

int RunNativeTests() {
    HRESULT apartment = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    if (FAILED(apartment)) {
        std::cerr << "cannot initialize COM apartment\n";
        return 1;
    }
    int result = 1;
    try {
        result = RunTests();
    } catch (const std::exception& error) {
        std::cerr << "fixture error: " << error.what() << '\n';
    }
    CoUninitialize();
    return result;
}
#endif

int main() {
    if (RunChainTests() != 0) {
        return 1;
    }
#ifdef _WIN32
    return RunNativeTests();
#else
    return 0;
#endif
}
