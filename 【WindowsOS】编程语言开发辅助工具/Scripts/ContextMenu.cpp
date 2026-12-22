// ContextMenu.cpp | JobsLanguageTools
// Created by Jobs on 2026年12月21日，星期一.
// 原生菜单只读项目标记；点击后复核白名单，再启动一个独立终端。
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <shlobj.h>
#include <shellapi.h>
#include <shlwapi.h>
#include <atomic>
#include <new>
#include <vector>
#include "LanguageMenu.h"
#include "ShortcutTarget.h"

const CLSID CLSID_JobsLanguageTools = {0x17e0ab68,0x8a1a,0x41a6,{0xb5,0x3a,0x90,0x8f,0xfb,0x7b,0xcd,0x3d}};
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
        if (data.dwFileAttributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT)) continue;
        entries.push_back(name);
        if (entries.size() >= 4096) {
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
    const bool readable = GetFileInformationByHandle(handle, &info) &&
        !(info.dwFileAttributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_OFFLINE));
    const DWORD limit = 128 * 1024;
    const DWORD count = info.nFileSizeHigh || info.nFileSizeLow > limit ? limit : info.nFileSizeLow;
    output.resize(count);
    const bool result = readable && (!count || ReadFile(handle, &output[0], count, &length, nullptr)) && length == count;
    CloseHandle(handle);
    return result;
}

static JobsLanguage::Kinds ProjectKinds(const std::wstring& path, JobsLanguage::Kinds enabled) {
    if (path.size() < 3 || path[1] != L':' || path[2] != L'\\' || PathIsUNCW(path.c_str())) return 0;
    const wchar_t drive[] = {path[0], L':', L'\\', 0};
    const UINT type = GetDriveTypeW(drive);
    if (type != DRIVE_FIXED && type != DRIVE_REMOVABLE) return 0;
    const JobsLanguage::Files files {PathKind, Entries, ReadMetadata};
    return JobsLanguage::Detect(files, path, enabled);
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

static bool ReadMenuSelection(const std::wstring& folder, JobsLanguage::MenuSelection& selected) {
    if (folder.empty()) return false;
    std::wstring root = folder;
    for (unsigned level = 0; level < 2; ++level) {
        const auto slash = root.find_last_of(L"\\/");
        if (slash == std::wstring::npos) return false;
        root.resize(slash);
    }
    const auto path = JobsLanguage::Join(root, L"menu-state.txt");
    if (PathKind(path) != 0) return false;
    std::string text, release;
    if (!ReadMetadata(path, text) || !JobsLanguage::ParseMenuState(text, release, selected)) return false;
    const int length = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, release.data(), static_cast<int>(release.size()), nullptr, 0);
    if (!length) return false;
    std::wstring configured(length, L'\0');
    return MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, release.data(), static_cast<int>(release.size()), &configured[0], length) &&
        CompareStringOrdinal(configured.c_str(), -1, folder.c_str(), -1, TRUE) == CSTR_EQUAL;
}

// 复用总面板语言；缺省与未知偏好沿用用户系统语言。
static size_t MenuLocale() {
    wchar_t profile[MAX_PATH] = {};
    if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, SHGFP_TYPE_CURRENT, profile))) {
        std::string text;
        if (ReadMetadata(JobsLanguage::Join(profile, L"Jobs\\WindowsExtension\\panel-preferences.json"), text)) {
            const auto key = text.find("\"Language\"");
            const auto colon = key == std::string::npos ? key : text.find(':', key + 10);
            const auto start = colon == std::string::npos ? colon : text.find_first_not_of(" \t\r\n", colon + 1);
            if (start != std::string::npos && text[start] == '"') {
                const auto end = text.find('"', start+1);
                const auto language = text.substr(start+1, end-start-1);
                for (size_t i = 0; i < 10; ++i) {
                    if (language == JobsLanguage::Locales[i]) return i;
                }
            }
        }
    }
    const auto lang = GetUserDefaultUILanguage();
    switch (PRIMARYLANGID(lang)) {
        case LANG_CHINESE:
            return SUBLANGID(lang) == SUBLANG_CHINESE_TRADITIONAL || SUBLANGID(lang) == SUBLANG_CHINESE_HONGKONG ||
                SUBLANGID(lang) == SUBLANG_CHINESE_MACAU ? 1 : 0;
        case LANG_TIBETAN: return 3;
        case LANG_JAPANESE: return 4;
        case LANG_FRENCH: return 5;
        case LANG_SPANISH: return 6;
        case LANG_GERMAN: return 7;
        case LANG_RUSSIAN: return 8;
        case LANG_KOREAN: return 9;
        default: return 2;
    }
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
    size_t locale = 0;
    std::vector<size_t> shownActions;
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
        shownActions.clear();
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
        shownActions.clear();
        if ((flags & CMF_DEFAULTONLY) || first > last) return MAKE_HRESULT(SEVERITY_SUCCESS, 0, 0);
        JobsLanguage::MenuSelection selected{};
        if (target.empty() || !ReadMenuSelection(ReleaseFolder(), selected)) return S_OK;
        const auto kinds = ProjectKinds(target, JobsLanguage::EnabledKinds(selected));
        auto visible = JobsLanguage::VisibleActions(kinds, selected);
        if (visible.empty() || visible.size() - 1 > last - first) return S_OK;
        locale = MenuLocale();
        wchar_t profile[MAX_PATH] = {};
        if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, SHGFP_TYPE_CURRENT, profile))) {
            const auto settings = JobsLanguage::Join(profile, L"Jobs\\WindowsExtension");
            for (const auto& category : JobsLanguage::Categories) {
                if (!(kinds & JobsLanguage::Bit(category.kind))) continue;
                const auto file = std::wstring(L"language-") + category.name + L"-order.txt";
                std::string text;
                if (ReadMetadata(JobsLanguage::Join(settings,file),text)) {
                    JobsLanguage::ApplyOrder(text,category.kind,visible);
                }
            }
        }
        UINT nextPosition = position;
        const auto rollback = [&](HMENU submenu) {
            if (submenu) DestroyMenu(submenu);
            while (nextPosition > position) DeleteMenu(menu, --nextPosition, MF_BYPOSITION);
            return E_FAIL;
        };
        for (const auto& category : JobsLanguage::Categories) {
            if (!(kinds & JobsLanguage::Bit(category.kind))) continue;
            HMENU submenu = CreatePopupMenu();
            if (!submenu) return rollback(nullptr);
            for (size_t offset = 0; offset < visible.size(); ++offset) {
                const auto& action = JobsLanguage::MenuActions[visible[offset]];
                if (action.kind != category.kind) continue;
                if (!AppendMenuW(submenu, MF_STRING, first + static_cast<UINT>(offset),
                    JobsLanguage::Title(action.title, locale))) return rollback(submenu);
            }
            if (!InsertMenuW(menu, nextPosition, MF_BYPOSITION | MF_POPUP,
                reinterpret_cast<UINT_PTR>(submenu), JobsLanguage::Title(category.title, locale))) return rollback(submenu);
            ++nextPosition;
        }
        shownActions = std::move(visible);
        return MAKE_HRESULT(SEVERITY_SUCCESS, 0, static_cast<USHORT>(shownActions.size()));
    }

    HRESULT STDMETHODCALLTYPE InvokeCommand(CMINVOKECOMMANDINFO* info) override {
        if (!info || HIWORD(info->lpVerb) || LOWORD(info->lpVerb) >= shownActions.size()) return E_INVALIDARG;
        const size_t index = shownActions[LOWORD(info->lpVerb)];
        const auto& action = JobsLanguage::MenuActions[index];
        const auto folder = ReleaseFolder();
        JobsLanguage::MenuSelection selected{};
        if (!ReadMenuSelection(folder, selected) || !selected[index] ||
            !ProjectKinds(target, JobsLanguage::Bit(action.kind))) return E_ACCESSDENIED;
        const auto script = JobsLanguage::Join(folder, L"Scripts\\Invoke.ps1");
        if (PathKind(script) != 0) return E_FAIL;
        wchar_t system[32768];
        const UINT systemLength = GetSystemDirectoryW(system, 32768);
        if (!systemLength || systemLength >= 32768) return E_FAIL;
        const auto powershell = JobsLanguage::Join(system, L"WindowsPowerShell\\v1.0\\powershell.exe");
        std::wstring command = Quote(powershell) + L" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File " + Quote(script)
            + L" -Action " + Quote(action.wideId) + L" -Target " + Quote(target)
            + L" -ContextMenuTitle " + Quote(JobsLanguage::Title(action.title, locale));
        if (command.size() >= 32767) return HRESULT_FROM_WIN32(ERROR_BAD_LENGTH);
        STARTUPINFOW startup = {};
        startup.cb = sizeof(startup);
        PROCESS_INFORMATION process = {};
        const DWORD processFlags = CREATE_NEW_CONSOLE;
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
    if (!IsEqualCLSID(clsid, CLSID_JobsLanguageTools)) return CLASS_E_CLASSNOTAVAILABLE;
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
