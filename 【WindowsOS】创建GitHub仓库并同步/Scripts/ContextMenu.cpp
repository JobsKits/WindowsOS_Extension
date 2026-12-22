// ContextMenu.cpp | JobsGitHubInitializer
// Created by Jobs on 2026年12月21日，星期一.
// Explorer resolves the folder once. Only the direct child is checked at display and invocation.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0602
#endif
#include <windows.h>
#include <shlobj.h>
#include <shellapi.h>
#include <shlwapi.h>
#include <atomic>
#include <new>
#include <vector>
#include <string>
#include "GitInitTarget.h"
#include "GitInitRuntime.h"
#include "ShortcutTarget.h"

const CLSID CLSID_JobsGitHubInitializer = {0x488d2312,0x788e,0x4521,{0x8a,0x19,0x9e,0x45,0x93,0x32,0x49,0xc7}};
static HMODULE moduleHandle;
static std::atomic<long> objects(0);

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
static std::wstring FileSystemPath(const std::wstring& path) {
    if (path.size() < MAX_PATH || path.compare(0, 4, L"\\\\?\\") == 0) return path;
    return JobsShortcutTarget::HasDriveRoot(path) ? L"\\\\?\\" + path : L"\\\\?\\UNC\\" + path.substr(2);
}

static bool MissingMarker(const std::wstring& path) {
    const auto marker = FileSystemPath(path);
    return GetFileAttributesW(marker.c_str()) == INVALID_FILE_ATTRIBUTES && GetLastError() == ERROR_FILE_NOT_FOUND;
}

static JobsGitInitializer::Target Snapshot(const std::wstring& path) {
    if (PathIsRootW(path.c_str())) return {};
    const auto full = FileSystemPath(path);
    HANDLE file = CreateFileW(full.c_str(), FILE_READ_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE |
        FILE_SHARE_DELETE, nullptr, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS | FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
    if (file == INVALID_HANDLE_VALUE) return {};
    std::unique_ptr<void, decltype(&CloseHandle)> cleanup(file, CloseHandle);
    BY_HANDLE_FILE_INFORMATION info{};
    if (GetFileType(file) != FILE_TYPE_DISK || !GetFileInformationByHandle(file, &info) ||
        !(info.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) ||
        (info.dwFileAttributes & (FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_DEVICE))) return {};
    const auto index = (static_cast<std::uint64_t>(info.nFileIndexHigh) << 32) | info.nFileIndexLow;
    return {path, info.dwVolumeSerialNumber, index};
}

class Menu final : public IShellExtInit, public IContextMenu {
    std::atomic<ULONG> references;
    std::wstring folder;
    std::wstring title;
    JobsGitInitializer::Target offered;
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
    HRESULT STDMETHODCALLTYPE Initialize(PCIDLIST_ABSOLUTE, IDataObject* selection, HKEY) override try {
        folder.clear();
        offered = {};
        std::wstring path;
        if (selection) {
            FORMATETC format = {CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
            struct Storage {
                STGMEDIUM value{};
                bool acquired = false;
                ~Storage() { if (acquired) ReleaseStgMedium(&value); }
            } storage;
            if (FAILED(selection->GetData(&format, &storage.value))) return S_OK;
            storage.acquired = true;
            const HDROP drop = static_cast<HDROP>(storage.value.hGlobal);
            if (!drop || DragQueryFileW(drop, 0xffffffff, nullptr, 0) != 1) return S_OK;
            const UINT length = DragQueryFileW(drop, 0, nullptr, 0);
            if (!length) return S_OK;
            std::vector<wchar_t> buffer(length + 1);
            if (DragQueryFileW(drop, 0, buffer.data(), length + 1) != length) return S_OK;
            path.assign(buffer.data(), length);
            if (!JobsShortcutTarget::Resolve(path)) return S_OK;
        }
        if (JobsShortcutTarget::IsAbsoluteFilePath(path)) folder = std::move(path);
        return S_OK;
    } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }
      catch (...) { return E_FAIL; }

    HRESULT STDMETHODCALLTYPE QueryContextMenu(HMENU menu, UINT position, UINT first, UINT last, UINT flags) override try {
        offered = {};
        if ((flags & CMF_DEFAULTONLY) || first > last || folder.empty()) return S_OK;
        if (!JobsGitHubInitializer::IsActiveRegistration(moduleHandle)) return S_OK;
        auto target = JobsGitInitializer::Candidate(folder, Snapshot, MissingMarker);
        if (target.path.empty()) return S_OK;
        title = JobsGitHubInitializer::MenuTitle(JobsGitHubInitializer::PreferredLanguage());
        if (!InsertMenuW(menu, position, MF_BYPOSITION | MF_STRING, first, title.c_str())) return E_FAIL;
        offered = std::move(target);
        return MAKE_HRESULT(SEVERITY_SUCCESS, 0, 1);
    } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }
      catch (...) { return E_FAIL; }

    HRESULT STDMETHODCALLTYPE InvokeCommand(CMINVOKECOMMANDINFO* info) override try {
        if (!info || offered.path.empty() || info->lpVerb != nullptr) return E_INVALIDARG;
        if (!JobsGitHubInitializer::IsActiveRegistration(moduleHandle)) return E_ACCESSDENIED;
        const auto target = JobsGitInitializer::Candidate(folder, Snapshot, MissingMarker);
        if (!offered.Matches(target)) return HRESULT_FROM_WIN32(ERROR_FILE_NOT_FOUND);

        wchar_t modulePath[32768];
        const DWORD length = GetModuleFileNameW(moduleHandle, modulePath, 32768);
        if (!length || length >= 32768) return E_FAIL;
        std::wstring release(modulePath);
        release.resize(release.find_last_of(L"\\/"));
        release.resize(release.find_last_of(L"\\/"));
        const std::wstring script = release + L"\\Scripts\\Invoke.ps1";
        wchar_t system[32768];
        const UINT count = GetSystemDirectoryW(system, 32768);
        if (!count || count >= 32768) return E_FAIL;
        const std::wstring powershell = std::wstring(system) + L"\\WindowsPowerShell\\v1.0\\powershell.exe";
        std::wstring command = Quote(powershell) + L" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File " + Quote(script) + L" -Target " + Quote(target.path)
            + L" -ContextMenuTitle " + Quote(title);
        if (command.size() >= 32767) return HRESULT_FROM_WIN32(ERROR_BAD_LENGTH);
        STARTUPINFOW startup = {};
        startup.cb = sizeof(startup);
        PROCESS_INFORMATION process = {};
        if (!CreateProcessW(powershell.c_str(), &command[0], nullptr, nullptr, FALSE, CREATE_NEW_CONSOLE, nullptr, release.c_str(), &startup, &process)) return HRESULT_FROM_WIN32(GetLastError());
        CloseHandle(process.hThread);
        CloseHandle(process.hProcess);
        return S_OK;
    } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }
      catch (...) { return E_FAIL; }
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
    if (!IsEqualCLSID(clsid, CLSID_JobsGitHubInitializer)) return CLASS_E_CLASSNOTAVAILABLE;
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
