// DesktopMenuOrderTests.cpp | WindowsOS@Extension
// Created by Jobs on 2026年11月18日，星期三.
// Compile all six real handlers; only Win32 menu, disk and desktop boundaries are synthetic.
#include <windows.h>
#include <shlobj.h>
#include <algorithm>
#include <array>
#include <atomic>
#include <fstream>
#include <iterator>
#include <new>
#include <vector>
#include <string>
#include <cwctype>
#include <iostream>
#include <stdexcept>
#include <set>
#include <limits>
#include <sstream>
#include <iomanip>
#include <map>
#include <functional>
#include "../../【WindowsOS】磁盘剩余空间/Scripts/DesktopMenuOrder.h"
#ifndef _WIN32
#define _WIN32 1
#endif

#define DllGetClassObject MenuOrderGetClass0
#define DllCanUnloadNow MenuOrderCanUnload0
namespace Handler0 {
#include "../../【WindowsOS】新建 Android 模拟器/Scripts/ContextMenu.cpp"
}
#undef DllGetClassObject
#undef DllCanUnloadNow
#define DllGetClassObject MenuOrderGetClass1
#define DllCanUnloadNow MenuOrderCanUnload1
namespace Handler1 {
#include "../../【WindowsOS】新建 Harmony 模拟器/Scripts/ContextMenu.cpp"
}
#undef DllGetClassObject
#undef DllCanUnloadNow
#define DllGetClassObject MenuOrderGetClass2
#define DllCanUnloadNow MenuOrderCanUnload2
namespace Handler2 {
#include "../../【WindowsOS】Android 模拟器检测与修复/Scripts/ContextMenu.cpp"
}
#undef DllGetClassObject
#undef DllCanUnloadNow
#define DllGetClassObject MenuOrderGetClass3
#define DllCanUnloadNow MenuOrderCanUnload3
namespace Handler3 {
#include "../../【WindowsOS】Harmony 模拟器检测与修复/Scripts/ContextMenu.cpp"
}
#undef DllGetClassObject
#undef DllCanUnloadNow
#define DllGetClassObject MenuOrderGetClass4
#define DllCanUnloadNow MenuOrderCanUnload4
namespace Handler4 {
#include "../../【WindowsOS】显示 ／ 隐藏文件/Scripts/ContextMenu.cpp"
}
#undef DllGetClassObject
#undef DllCanUnloadNow
#define DllGetClassObject MenuOrderGetClass5
#define DllCanUnloadNow MenuOrderCanUnload5
namespace Handler5 {
#include "../../【WindowsOS】磁盘剩余空间/Scripts/ContextMenu.cpp"
}
#undef DllGetClassObject
#undef DllCanUnloadNow

struct Row {
    UINT command;
    ULONG_PTR data;
    UINT state;
    std::wstring title;
};
struct FakeMenu { std::vector<Row> rows; };
static DWORD lastError = ERROR_ACCESS_DENIED;
static bool failCount = false, failRead = false, failInsert = false;
static DWORD hiddenPreference = 2;
static LSTATUS hiddenResult = ERROR_SUCCESS;
static unsigned short architecture = PROCESSOR_ARCHITECTURE_AMD64;
static unsigned checks = 0, processStarts = 0, cases = 0;
static void Require(bool value, const char* message) {
    if (!value) throw std::runtime_error(message);
    ++checks;
}
int GetMenuItemCount(HMENU value) {
    if (failCount || !value) return -1;
    return static_cast<int>(static_cast<FakeMenu*>(value)->rows.size());
}
BOOL GetMenuItemInfoW(HMENU value, UINT index, BOOL byPosition, MENUITEMINFOW* item) {
    Require(byPosition && item->cbSize == sizeof(*item) && item->fMask == MIIM_DATA, "scan only opaque item data by position");
    if (failRead || !value) return FALSE;
    const auto& rows = static_cast<FakeMenu*>(value)->rows;
    if (index >= rows.size()) return FALSE;
    item->dwItemData = rows[index].data;
    return TRUE;
}
BOOL InsertMenuItemW(HMENU value, UINT index, BOOL byPosition, const MENUITEMINFOW* item) {
    Require(byPosition && item->cbSize == sizeof(*item), "native insertion uses structure size and positional indexing");
    Require(item->fMask == (MIIM_DATA | MIIM_STRING | MIIM_ID | MIIM_STATE), "insert transfers title, command, state and integer ordering data");
    if (failInsert || !value) return FALSE;
    auto& rows = static_cast<FakeMenu*>(value)->rows;
    if (index > rows.size()) return FALSE;
    rows.insert(rows.begin() + index, {item->wID, item->dwItemData, item->fState, item->dwTypeData});
    return TRUE;
}
DWORD GetLastError() { return lastError; }
void GetNativeSystemInfo(SYSTEM_INFO* info) { info->wProcessorArchitecture = architecture; }
BOOL ILIsEmpty(PCIDLIST_ABSOLUTE folder) { return !folder || !*static_cast<const wchar_t*>(folder); }
HRESULT SHGetKnownFolderPath(REFIID, DWORD, HANDLE, PWSTR* output) {
    const wchar_t* desktop = L"C:\\Users\\Jobs\\Desktop";
    *output = new wchar_t[std::wcslen(desktop) + 1];
    std::wcscpy(*output, desktop);
    return S_OK;
}
BOOL SHGetPathFromIDListEx(PCIDLIST_ABSOLUTE folder, wchar_t* output, DWORD length, UINT) {
    const auto path = static_cast<const wchar_t*>(folder);
    if (!path || std::wcslen(path) >= length) return FALSE;
    std::wcscpy(output, path);
    return TRUE;
}
void CoTaskMemFree(void* value) { delete[] static_cast<wchar_t*>(value); }
LSTATUS RegGetValueW(HKEY, LPCWSTR, LPCWSTR, DWORD, DWORD*, void* value, DWORD*) {
    *static_cast<DWORD*>(value) = hiddenPreference;
    return hiddenResult;
}
BOOL SetThreadErrorMode(DWORD, DWORD* previous) { if (previous) *previous = 0; return TRUE; }
HMODULE GetModuleHandleW(LPCWSTR) { return reinterpret_cast<HMODULE>(1); }
FARPROC GetProcAddress(HMODULE, const char*) { return nullptr; }
HANDLE FindFirstVolumeW(wchar_t*, DWORD) { throw std::runtime_error("unavailable synthetic API must avoid enumeration"); }
BOOL FindNextVolumeW(HANDLE, wchar_t*, DWORD) { return FALSE; }
BOOL FindVolumeClose(HANDLE) { return TRUE; }
UINT GetDriveTypeW(LPCWSTR) { return DRIVE_FIXED; }
BOOL GetVolumePathNamesForVolumeNameW(LPCWSTR, wchar_t*, DWORD, DWORD*) { return FALSE; }
BOOL GetVolumeInformationW(LPCWSTR, wchar_t*, DWORD, DWORD*, DWORD*, DWORD*, wchar_t*, DWORD) { return FALSE; }
LANGID GetUserDefaultUILanguage() { return 0x804; }
static DWORD selectionCount = 0;
static const std::wstring projectRoot = L"C:\\项目 & 100%";
static std::wstring selectedPath = projectRoot;
static std::map<std::wstring, std::string> files;
static DWORD projectAttributes = FILE_ATTRIBUTE_DIRECTORY;
static bool allowLaunch = false;
static std::wstring commandLine;
HRESULT SHCreateShellItemArrayFromDataObject(IDataObject*, REFIID, void** output) {
    static IShellItemArray array;
    *output = &array;
    return S_OK;
}
HRESULT IShellItemArray::GetCount(DWORD* count) { *count = selectionCount; return S_OK; }
HRESULT IShellItemArray::GetItemAt(DWORD index, IShellItem** output) {
    Require(index == 0 && selectionCount == 1, "only a single selected item is read");
    static IShellItem item;
    *output = &item;
    return S_OK;
}
HRESULT IShellItem::GetDisplayName(UINT kind, PWSTR* output) {
    Require(kind == SIGDN_FILESYSPATH, "query filesystem path only");
    *output = new wchar_t[selectedPath.size() + 1];
    std::wcscpy(*output, selectedPath.c_str());
    return S_OK;
}
BOOL PathIsUNCW(LPCWSTR path) { return path[0] == L'\\' && path[1] == L'\\'; }
DWORD GetFileAttributesW(LPCWSTR path) {
    const std::wstring name(path);
    if (name == projectRoot) return projectAttributes;
    if (files.count(name)) return 0;
    return INVALID_FILE_ATTRIBUTES;
}
HANDLE FindFirstFileW(LPCWSTR, WIN32_FIND_DATAW*) { return INVALID_HANDLE_VALUE; }
BOOL FindNextFileW(HANDLE, WIN32_FIND_DATAW*) { return FALSE; }
BOOL FindClose(HANDLE) { return TRUE; }
HANDLE CreateFileW(LPCWSTR path, DWORD access, DWORD, void*, DWORD mode, DWORD flags, HANDLE) {
    Require(access == GENERIC_READ && mode == OPEN_EXISTING && flags == FILE_FLAG_OPEN_REPARSE_POINT,
            "read metadata only without following links");
    return &files.at(path);
}
BOOL GetFileInformationByHandle(HANDLE file, BY_HANDLE_FILE_INFORMATION* info) {
    info->nFileSizeLow = static_cast<DWORD>(static_cast<std::string*>(file)->size());
    return TRUE;
}
BOOL ReadFile(HANDLE file, void* output, DWORD length, DWORD* read, void*) {
    std::memcpy(output, static_cast<std::string*>(file)->data(), length);
    *read = length;
    return TRUE;
}
DWORD GetModuleFileNameW(HMODULE, wchar_t* output, DWORD) {
    Require(allowLaunch, "menu generation must not route a process");
    std::wcscpy(output, L"C:\\release\\bin\\Simulator.dll");
    return static_cast<DWORD>(std::wcslen(output));
}
UINT GetSystemDirectoryW(wchar_t* output, UINT) {
    std::wcscpy(output, L"C:\\Windows\\System32");
    return static_cast<UINT>(std::wcslen(output));
}
BOOL CreateProcessW(LPCWSTR, wchar_t* command, void*, void*, BOOL, DWORD, void*, LPCWSTR, STARTUPINFOW*, PROCESS_INFORMATION*) {
    Require(allowLaunch, "menu generation must not execute business");
    ++processStarts;
    commandLine = command;
    return TRUE;
}
BOOL CloseHandle(HANDLE) { return TRUE; }

static const std::array<UINT, 6> ranks = {{10, 20, 30, 40, 50, 60}};
static std::vector<UINT> OrderedRanks(const FakeMenu& menu) {
    std::vector<UINT> result;
    for (const auto& row : menu.rows) {
        UINT rank = 0;
        if (JobsDesktopMenuOrder::ReadRank(row.data, rank)) result.push_back(rank);
    }
    return result;
}
static std::vector<Row> ForeignRows(const FakeMenu& menu) {
    std::vector<Row> result;
    for (const auto& row : menu.rows) {
        UINT rank = 0;
        if (!JobsDesktopMenuOrder::ReadRank(row.data, rank)) result.push_back(row);
    }
    return result;
}

int main() {
    const auto make = [] {
        return std::array<IContextMenu*, 6> {{new Handler0::Menu(), new Handler1::Menu(),
            new Handler2::Menu(), new Handler3::Menu(), new Handler4::Menu(), new Handler5::Menu()}};
    };
    auto handlers = make();
    const auto initialize = [&](PCIDLIST_ABSOLUTE folder, IDataObject* selection) {
        for (auto* handler : handlers) {
            void* init = nullptr;
            Require(handler->QueryInterface(IID_IShellExtInit, &init) == S_OK, "production handler retains initialization interface");
            auto* shellInit = static_cast<IShellExtInit*>(init);
            Require(shellInit->Initialize(folder, selection, nullptr) == S_OK, "production initialization succeeds");
            shellInit->Release();
        }
    };
    initialize(nullptr, nullptr);
    // Every subset and callback permutation, with shell positions at either edge or between unrelated rows.
    for (unsigned mask = 0; mask < 64; ++mask) {
        std::vector<int> permutation;
        for (unsigned feature = 0; feature < 6; ++feature) if (mask & (1u << feature)) permutation.push_back(static_cast<int>(feature));
        do {
            for (unsigned mode = 0; mode < 3; ++mode) {
                FakeMenu menu {{{7, 0, MFS_ENABLED, L"System before"}, {9, 0x4a4f4211u, MFS_ENABLED, L"Not a known Jobs rank"},
                                {11, static_cast<ULONG_PTR>(0x4a4f430au), MFS_DISABLED, L"Foreign namespace"}}};
                const auto foreign = menu.rows;
                std::vector<UINT> expected;
                for (const int feature : permutation) {
                    const UINT suggested = mode == 0 ? 0 : mode == 1 ? static_cast<UINT>(menu.rows.size()) : 1;
                    const UINT command = 100 + static_cast<UINT>(feature) * 13;
                    Require(handlers[feature]->QueryContextMenu(&menu, suggested, command, command, 0) == 1, "each real handler consumes exactly one command even in shuffled callbacks");
                    expected.push_back(ranks[feature]);
                    std::sort(expected.begin(), expected.end());
                    Require(OrderedRanks(menu) == expected, "every partial callback sequence is already ordered");
                    const auto inserted = std::find_if(menu.rows.begin(), menu.rows.end(), [command](const Row& row) { return row.command == command; });
                    Require(inserted != menu.rows.end() && inserted->data == JobsDesktopMenuOrder::ItemData(static_cast<JobsDesktopMenuOrder::Rank>(ranks[feature])), "command id remains mapped to its original handler");
                }
                const auto preserved = ForeignRows(menu);
                Require(preserved.size() == foreign.size(), "does not consume another handler's rows");
                for (size_t i = 0; i < preserved.size(); ++i) {
                    Require(preserved[i].command == foreign[i].command && preserved[i].data == foreign[i].data &&
                            preserved[i].state == foreign[i].state && preserved[i].title == foreign[i].title, "preserves all third party fields and relative order");
                }
                ++cases;
            }
        } while (std::next_permutation(permutation.begin(), permutation.end()));
    }
    FakeMenu menu;
    for (auto* handler : handlers) {
        Require(handler->QueryContextMenu(&menu, 0, 1, 1, CMF_DEFAULTONLY) == 0, "default-action probes add no row");
        Require(handler->QueryContextMenu(&menu, 0, 2, 1, 0) == 0, "invalid command range adds no row");
        Require(handler->InvokeCommand(nullptr) == E_INVALIDARG, "invalid invocation remains rejected");
    }
    Require(menu.rows.empty(), "rejected probes do not alter menu");
    initialize(L"C:\\Other", nullptr);
    for (size_t feature = 0; feature < 5; ++feature) {
        Require(handlers[feature]->QueryContextMenu(&menu, 0, 1, 1, 0) == 0, "desktop-specific actions stay hidden outside Desktop");
    }
    IDataObject selection;
    initialize(nullptr, &selection);
    for (size_t feature = 0; feature < 5; ++feature) {
        Require(handlers[feature]->QueryContextMenu(&menu, 0, 1, 1, 0) == 0, "desktop-specific actions stay hidden on selected objects");
    }
    initialize(nullptr, nullptr);
    architecture = PROCESSOR_ARCHITECTURE_ARM64;
    Require(handlers[1]->QueryContextMenu(&menu, 0, 1, 1, 0) == 0, "Harmony creation retains original native x64 gate");
    architecture = PROCESSOR_ARCHITECTURE_AMD64;
    hiddenResult = ERROR_ACCESS_DENIED;
    Require(handlers[4]->QueryContextMenu(&menu, 0, 1, 1, 0) == 1, "unknown hidden-file preference still produces ranked disabled row");
    Require(menu.rows.back().state == MFS_DISABLED, "unknown hidden-file state cannot be invoked");
    Require(handlers[4]->InvokeCommand(nullptr) == E_INVALIDARG, "unknown preference does not route business");
    hiddenResult = ERROR_SUCCESS;
    for (unsigned failure = 0; failure < 3; ++failure) {
        menu.rows = {{7, 0, MFS_ENABLED, L"System"}};
        failCount = failure == 0; failRead = failure == 1; failInsert = failure == 2;
        for (auto* handler : handlers) {
            Require(handler->QueryContextMenu(&menu, 0, 1, 1, 0) == HRESULT_FROM_WIN32(ERROR_ACCESS_DENIED), "native menu failure propagates exact failure, not successful command count");
            Require(menu.rows.size() == 1 && menu.rows[0].command == 7, "failed menu mutation preserves prior rows");
        }
        failCount = failRead = failInsert = false;
    }
    UINT rank = 0;
    Require(!JobsDesktopMenuOrder::ReadRank(static_cast<ULONG_PTR>(0x4a4f420bu), rank), "unknown rank is foreign data");
    if (sizeof(ULONG_PTR) > 4) {
        Require(!JobsDesktopMenuOrder::ReadRank(static_cast<ULONG_PTR>(0x100000000ull | 0x4a4f420aull), rank), "upper pointer bits must also match the integer namespace");
    }
    Require(processStarts == 0, "every permutation and failure stays read only");

    const auto expectProject = [&](const std::vector<int>& expected) {
        const std::array<std::wstring, 4> titles = {{L"📱 新建Android模拟器", L"🌈 新建鸿蒙模拟器",
            L"🩺 Android模拟器检测与修复", L"🧰 鸿蒙模拟器检测与修复"}};
        initialize(L"C:\\", &selection);
        std::array<int, 4> order = {{0, 1, 2, 3}};
        do {
            FakeMenu popup;
            for (const int feature : order) {
                const bool visible = std::find(expected.begin(), expected.end(), feature) != expected.end();
                Require(handlers[feature]->QueryContextMenu(&popup, 0, 50 + feature, 50 + feature, 0) == (visible ? 1 : 0),
                        "each simulator handler only contributes a top-level item on supported projects");
            }
            Require(popup.rows.size() == expected.size(), "exact project menu size");
            for (size_t i = 0; i < expected.size(); ++i) {
                Require(popup.rows[i].title == titles[expected[i]] && popup.rows[i].command == 50u + expected[i],
                        "platform order, localized title and original command binding");
            }
        } while (std::next_permutation(order.begin(), order.end()));
    };
    selectionCount = 1;
    expectProject({});
    files[projectRoot + L"\\build.gradle.kts"] = "// id(\"com.android.application\")";
    expectProject({});
    files[projectRoot + L"\\build.gradle.kts"] = "plugins { id(\"com.android.application\") }";
    expectProject({0, 2});
    files[projectRoot + L"\\package.json"] = R"({"dependencies":{"react-native":"0.80"}})";
    expectProject({});
    files.clear();
    files[projectRoot + L"\\build-profile.json5"] = "{}";
    expectProject({});
    files[projectRoot + L"\\oh-package.json5"] = "{}";
    expectProject({1, 3});
    files[projectRoot + L"\\pubspec.yaml"] = "dependencies:\n  flutter:\n    sdk: flutter\n";
    expectProject({0, 2, 1, 3});
    files.erase(projectRoot + L"\\oh-package.json5");
    files.erase(projectRoot + L"\\build-profile.json5");
    expectProject({0, 2, 1, 3});
    architecture = PROCESSOR_ARCHITECTURE_ARM64;
    expectProject({0, 2, 3});
    architecture = PROCESSOR_ARCHITECTURE_AMD64;
    selectionCount = 2;
    expectProject({});
    selectionCount = 1;
    projectAttributes |= FILE_ATTRIBUTE_REPARSE_POINT;
    expectProject({});
    projectAttributes = 0;
    expectProject({});
    projectAttributes = FILE_ATTRIBUTE_DIRECTORY;
    selectedPath = L"\\\\server\\share";
    expectProject({});
    selectedPath = projectRoot;
    expectProject({0, 2, 1, 3});
    CMINVOKECOMMANDINFO invoke = {};
    files.clear();
    for (int feature = 0; feature < 4; ++feature) {
        Require(handlers[feature]->InvokeCommand(&invoke) == E_INVALIDARG, "project markers rechecked on click");
    }
    Require(processStarts == 0, "invalid clicks and project menu queries never launch tools");
    files[projectRoot + L"\\pubspec.yaml"] = "dependencies: {flutter: {sdk: flutter}}";
    expectProject({0, 2, 1, 3});
    allowLaunch = true;
    for (int feature = 0; feature < 4; ++feature) {
        Require(handlers[feature]->InvokeCommand(&invoke) == S_OK, "valid click reaches packaged launcher");
        Require(commandLine.find(LR"(-File "C:\release\Scripts\OpenCmd.ps1" -Target "C:\Users\Jobs\Desktop")") != std::wstring::npos &&
                commandLine.find(projectRoot) == std::wstring::npos, "only the trusted desktop target reaches the original action");
    }
    Require(processStarts == 4, "one launch per valid action");
    for (auto* handler : handlers) Require(handler->Release() == 0, "releases all production handlers");
    std::cout << "PASS: DesktopMenuOrderTests (" << cases << " subset/callback/position cases, " << checks << " assertions)\n";
}

