// ContextMenu.cpp | JobsFrontendTools
// Created by Jobs on 2026年11月28日，星期六.
// 原生菜单只读项目标记；顶层图形入口不创建多余控制台。
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <shlobj.h>
#include <shellapi.h>
#include <shlwapi.h>
#include <atomic>
#include <new>
#include <vector>
#include "FrontendMenu.h"
#include "ShortcutTarget.h"

const CLSID CLSID_JobsFrontendTools = {0xc7ac160b,0x0ba5,0x43df,{0x9e,0x54,0xd4,0x45,0x18,0x56,0x07,0x00}};
static HMODULE moduleHandle;
static std::atomic<long> objects(0);

static int PathKind(const std::wstring& path) {
    const DWORD flags = GetFileAttributesW(path.c_str());
    if (flags == INVALID_FILE_ATTRIBUTES) {
        const DWORD error = GetLastError();
        return error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND ? -1 : 2;
    }
    if (flags & FILE_ATTRIBUTE_REPARSE_POINT) return 2;
    const size_t rootBoundary = 3;
    std::wstring parent = path;
    while (parent.size() > rootBoundary) {
        const auto slash = parent.find_last_of(L"\\/");
        if (slash == std::wstring::npos || slash < rootBoundary) break;
        parent.resize(slash);
        const DWORD attributes = GetFileAttributesW(parent.c_str());
        if (attributes == INVALID_FILE_ATTRIBUTES || (attributes & FILE_ATTRIBUTE_REPARSE_POINT)) return 2;
    }
    return (flags & FILE_ATTRIBUTE_DIRECTORY) ? 1 : 0;
}
static bool Entries(const std::wstring& path, std::vector<std::wstring>& entries) {
    if (PathKind(path) != 1) return false;
    WIN32_FIND_DATAW data;
    const std::wstring pattern = path + L"\\*";
    HANDLE find = FindFirstFileW(pattern.c_str(), &data);
    if (find == INVALID_HANDLE_VALUE) return GetLastError() == ERROR_FILE_NOT_FOUND;
    do {
        const std::wstring name(data.cFileName);
        if (name == L"." || name == L"..") continue;
        entries.push_back(name);
        if (entries.size() >= 1024) {
            FindClose(find);
            return true;
        }
    } while (FindNextFileW(find, &data));
    const bool okay = GetLastError() == ERROR_NO_MORE_FILES;
    FindClose(find);
    return okay;
}
static bool ReadMetadata(const std::wstring& path, std::string& output) {
    if (PathKind(path) != 0) return false;
    HANDLE handle = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
        nullptr, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
    if (handle == INVALID_HANDLE_VALUE) return false;
    BY_HANDLE_FILE_INFORMATION info = {};
    DWORD length = 0;
    const bool bounded = GetFileInformationByHandle(handle, &info) &&
        !(info.dwFileAttributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) &&
        !info.nFileSizeHigh && info.nFileSizeLow <= 1024 * 1024;
    if (bounded) output.resize(info.nFileSizeLow);
    const bool result = bounded && (output.empty() || ReadFile(handle, &output[0], info.nFileSizeLow, &length, nullptr))
        && length == info.nFileSizeLow;
    CloseHandle(handle);
    return result;
}

static JobsFrontend::Kind ProjectKind(const std::wstring& path) {
    if (path.size() < 3 || path[1] != L':' || path[2] != L'\\' || PathIsUNCW(path.c_str())) return JobsFrontend::Kind::None;
    const wchar_t drive[] = {path[0], L':', L'\\', 0};
    const UINT type = GetDriveTypeW(drive);
    if (type != DRIVE_FIXED && type != DRIVE_REMOVABLE) return JobsFrontend::Kind::None;
    const JobsFrontend::Files files {PathKind, Entries, ReadMetadata};
    return JobsFrontend::Detect(files, path);
}

static std::wstring ReleaseFolder() {
    wchar_t modulePath[32768];
    const DWORD length = GetModuleFileNameW(moduleHandle, modulePath, 32768);
    if (!length || length >= 32768) return {};
    std::wstring folder(modulePath, length);
    for (unsigned level = 0; level < 2; ++level) {
        const auto slash = folder.find_last_of(L"\\/");
        if (slash == std::wstring::npos) return {};
        folder.resize(slash);
    }
    return folder;
}

static bool ReadMenuSelection(const std::wstring& folder, JobsFrontend::MenuSelection& selected) {
    if (folder.empty()) return false;
    std::wstring root = folder;
    for (unsigned level = 0; level < 2; ++level) {
        const auto slash = root.find_last_of(L"\\/");
        if (slash == std::wstring::npos) return false;
        root.resize(slash);
    }
    const auto path = JobsFrontend::Join(root, L"menu-state.txt");
    if (PathKind(path) != 0) return false;
    std::string text, release;
    if (!ReadMetadata(path, text) || !JobsFrontend::ParseMenuState(text, release, selected)) return false;
    const int length = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, release.data(), static_cast<int>(release.size()), nullptr, 0);
    if (!length) return false;
    std::wstring configured(length, L'\0');
    return MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, release.data(), static_cast<int>(release.size()), &configured[0], length) &&
        CompareStringOrdinal(configured.c_str(), -1, folder.c_str(), -1, TRUE) == CSTR_EQUAL;
}

static std::wstring Quote(const std::wstring& value) {
    std::wstring result = L"\"";
    size_t slashes = 0;
    for (wchar_t c : value) {
        if (c == L'\\') { ++slashes; continue; }
        result.append(c == L'"' ? slashes * 2 + 1 : slashes, L'\\');
        result += c;
        slashes = 0;
    }
    result.append(slashes * 2, L'\\');
    return result + L"\"";
}
class Menu final : public IShellExtInit, public IContextMenu {
    std::atomic<ULONG> references;
    std::wstring target;
    JobsFrontend::Kind shownKind = JobsFrontend::Kind::None;
    JobsFrontend::VisibleMenuActions shownActions;
public:
    Menu() : references(1) { ++objects; }
    ~Menu() { --objects; }
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID iid, void** output) override {
        if (!output) return E_POINTER;
        *output = nullptr;
        if (IsEqualIID(iid, IID_IUnknown) || IsEqualIID(iid, IID_IShellExtInit)) *output = static_cast<IShellExtInit*>(this);
        else if (IsEqualIID(iid, IID_IContextMenu)) *output = static_cast<IContextMenu*>(this);
        else return E_NOINTERFACE;
        AddRef();
        return S_OK;
    }
    ULONG STDMETHODCALLTYPE AddRef() override { return ++references; }
    ULONG STDMETHODCALLTYPE Release() override { ULONG count = --references; if (!count) delete this; return count; }
    HRESULT STDMETHODCALLTYPE Initialize(PCIDLIST_ABSOLUTE, IDataObject* selection, HKEY) override {
        target.clear();
        shownKind = JobsFrontend::Kind::None;
        shownActions = {};
        if (!selection) return S_OK;
        FORMATETC format = {CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
        STGMEDIUM medium = {};
        if (FAILED(selection->GetData(&format, &medium))) return S_OK;
        HDROP drop = static_cast<HDROP>(medium.hGlobal);
        if (drop && DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0) == 1) {
            const UINT length = DragQueryFileW(drop, 0, nullptr, 0);
            if (length > 0 && length < 32768) {
                std::vector<wchar_t> path(length + 1);
                if (DragQueryFileW(drop, 0, path.data(), length + 1) == length) target.assign(path.data(), length);
            }
        }
        ReleaseStgMedium(&medium);
        if (target.size() >= 3 && target[1] == L':' && target[2] == L'\\') {
            const wchar_t drive[] = {target[0], L':', L'\\', 0};
            const UINT type = GetDriveTypeW(drive);
            if (type == DRIVE_FIXED || type == DRIVE_REMOVABLE) JobsShortcutTarget::Resolve(target);
            else target.clear();
        } else target.clear();
        return S_OK;
    }

    HRESULT STDMETHODCALLTYPE QueryContextMenu(HMENU menu, UINT position, UINT first, UINT last, UINT flags) override {
        shownKind = JobsFrontend::Kind::None;
        shownActions = {};
        if ((flags & CMF_DEFAULTONLY) || first > last) return MAKE_HRESULT(SEVERITY_SUCCESS, 0, 0);
        const auto kind = ProjectKind(target);
        const size_t group = JobsFrontend::CategoryIndex(kind);
        if (group >= JobsFrontend::Categories.size()) return MAKE_HRESULT(SEVERITY_SUCCESS, 0, 0);
        JobsFrontend::MenuSelection selected{};
        if (!ReadMenuSelection(ReleaseFolder(), selected)) return MAKE_HRESULT(SEVERITY_SUCCESS, 0, 0);
        const auto& category = JobsFrontend::Categories[group];
        const auto& actions = JobsFrontend::MenuActions;
        const auto visible = JobsFrontend::VisibleActions(selected, group, JobsPanelOrder::Load());
        if (visible.count == 0 || visible.count - 1 > last - first) return MAKE_HRESULT(SEVERITY_SUCCESS, 0, 0);
        HMENU submenu = nullptr;
        for (size_t offset = 0; offset < visible.count; ++offset) {
            const auto& action = actions[visible.indices[offset]];
            if (action.topLevelGroup) continue;
            if (!submenu) submenu = CreatePopupMenu();
            if (!submenu) return E_FAIL;
            if (!AppendMenuW(submenu, MF_STRING, first + static_cast<UINT>(offset), JobsFrontend::MenuActionTitle(category, action))) {
                DestroyMenu(submenu);
                return E_FAIL;
            }
        }

        UINT nextPosition = position;
        const auto rollback = [&]() {
            if (submenu) DestroyMenu(submenu);
            while (nextPosition > position) DeleteMenu(menu, --nextPosition, MF_BYPOSITION);
        };
        for (size_t offset = 0; offset < visible.count; ++offset) {
            const auto& action = actions[visible.indices[offset]];
            if (!action.topLevelGroup) continue;
            if (!InsertMenuW(menu, nextPosition, MF_BYPOSITION | MF_STRING,
                first + static_cast<UINT>(offset), JobsFrontend::MenuActionTitle(category, action))) {
                rollback();
                return E_FAIL;
            }
            ++nextPosition;
        }
        if (submenu && !InsertMenuW(menu, nextPosition, MF_BYPOSITION | MF_POPUP,
            reinterpret_cast<UINT_PTR>(submenu), category.title)) {
            rollback();
            return E_FAIL;
        }
        shownKind = kind;
        shownActions = visible;
        return MAKE_HRESULT(SEVERITY_SUCCESS, 0, static_cast<USHORT>(visible.count));
    }

    HRESULT STDMETHODCALLTYPE InvokeCommand(CMINVOKECOMMANDINFO* info) override {
        const auto& actions = JobsFrontend::MenuActions;
        if (!info || HIWORD(info->lpVerb) || LOWORD(info->lpVerb) >= shownActions.count) return E_INVALIDARG;
        const size_t action = shownActions.indices[LOWORD(info->lpVerb)];
        if (shownKind == JobsFrontend::Kind::None || ProjectKind(target) != shownKind) {
            MessageBoxW(info->hwnd, L"工程类型已变化，请重新打开右键菜单。", L"前端开发相关辅助工具", MB_OK | MB_ICONINFORMATION);
            return E_ACCESSDENIED;
        }
        const size_t group = JobsFrontend::CategoryIndex(shownKind);
        auto folder = ReleaseFolder();
        JobsFrontend::MenuSelection selected{};
        if (group >= JobsFrontend::Categories.size() ||
            !ReadMenuSelection(folder, selected) || !selected[group][action]) return E_ACCESSDENIED;
        const auto& category = JobsFrontend::Categories[group];
        const auto script = JobsFrontend::Join(folder, L"Scripts\\Invoke.ps1");
        if (PathKind(script) != 0) return E_FAIL;
        wchar_t system[32768];
        const UINT systemLength = GetSystemDirectoryW(system, 32768);
        if (!systemLength || systemLength >= 32768) return E_FAIL;
        const auto powershell = JobsFrontend::Join(system, L"WindowsPowerShell\\v1.0\\powershell.exe");
        std::wstring command = Quote(powershell) + L" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File " + Quote(script)
            + L" -Kind " + Quote(category.wideId) + L" -Action " + Quote(actions[action].wideId) + L" -Target " + Quote(target)
            + L" -ContextMenuTitle " + Quote(JobsFrontend::MenuActionTitle(category, actions[action]));
        if (command.size() >= 32767) return HRESULT_FROM_WIN32(ERROR_BAD_LENGTH);
        STARTUPINFOW startup = {};
        startup.cb = sizeof(startup);
        PROCESS_INFORMATION process = {};
        const DWORD processFlags = actions[action].topLevelGroup ? CREATE_NO_WINDOW : CREATE_NEW_CONSOLE;
        if (!CreateProcessW(powershell.c_str(), &command[0], nullptr, nullptr, FALSE, processFlags, nullptr, folder.c_str(), &startup, &process)) {
            return HRESULT_FROM_WIN32(GetLastError());
        }
        CloseHandle(process.hThread);
        CloseHandle(process.hProcess);
        return S_OK;
    }
    HRESULT STDMETHODCALLTYPE GetCommandString(UINT_PTR, UINT, UINT*, LPSTR, UINT) override { return E_NOTIMPL; }
};
class Factory final : public IClassFactory {
    std::atomic<ULONG> references;
public:
    Factory() : references(1) { ++objects; }
    ~Factory() { --objects; }
    HRESULT STDMETHODCALLTYPE QueryInterface(REFIID iid, void** output) override {
        if (!output) return E_POINTER;
        *output = nullptr;
        if (!IsEqualIID(iid, IID_IUnknown) && !IsEqualIID(iid, IID_IClassFactory)) return E_NOINTERFACE;
        *output = static_cast<IClassFactory*>(this); AddRef(); return S_OK;
    }
    ULONG STDMETHODCALLTYPE AddRef() override { return ++references; }
    ULONG STDMETHODCALLTYPE Release() override { ULONG count = --references; if (!count) delete this; return count; }
    HRESULT STDMETHODCALLTYPE CreateInstance(IUnknown* outer, REFIID iid, void** output) override {
        if (outer) return CLASS_E_NOAGGREGATION;
        Menu* instance = new (std::nothrow) Menu();
        if (!instance) return E_OUTOFMEMORY;
        const HRESULT result = instance->QueryInterface(iid, output);
        instance->Release();
        return result;
    }
    HRESULT STDMETHODCALLTYPE LockServer(BOOL lock) override { if (lock) ++objects; else --objects; return S_OK; }
};
extern "C" HRESULT __stdcall DllGetClassObject(REFCLSID clsid, REFIID iid, void** output) {
    if (!IsEqualCLSID(clsid, CLSID_JobsFrontendTools)) return CLASS_E_CLASSNOTAVAILABLE;
    Factory* factory = new (std::nothrow) Factory();
    if (!factory) return E_OUTOFMEMORY;
    const HRESULT result = factory->QueryInterface(iid, output);
    factory->Release();
    return result;
}
extern "C" HRESULT __stdcall DllCanUnloadNow() { return objects.load() == 0 ? S_OK : S_FALSE; }
BOOL WINAPI DllMain(HINSTANCE instance, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) { moduleHandle = instance; }
    return TRUE;
}
