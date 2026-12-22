// ContextMenu.cpp | JobsGitEmptyCommitPusher
// Created by Jobs on 2026年12月21日，星期一.
// Explorer resolves the folder once. Recheck the nearest repository root both on display and on invocation.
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
#include "GitPushTarget.h"
#include "GitPushMenu.h"
#include "GitPushRuntime.h"
#include "ShortcutTarget.h"

const CLSID CLSID_JobsGitEmptyCommitPusher = {0xb0cc5cd8,0x9f3d,0x4fb8,{0xa3,0xf0,0xcc,0x70,0xf1,0x57,0x03,0xee}};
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

static bool IsPlainPath(const std::wstring& path, bool directory) {
    const DWORD attributes = JobsShortcutTarget::FileAttributes(path);
    if (attributes == INVALID_FILE_ATTRIBUTES || (attributes & FILE_ATTRIBUTE_REPARSE_POINT)) return false;
    if (!!(attributes & FILE_ATTRIBUTE_DIRECTORY) != directory) return false;
    // 拒绝目录祖先中的 junction / symlink，和点击后的验证保持相同边界。
    std::wstring parent = path;
    while (parent.size() > 3) {
        const size_t slash = parent.find_last_of(L"\\/");
        if (slash == std::wstring::npos || slash < 3) break;
        parent.resize(slash);
        const DWORD flags = JobsShortcutTarget::FileAttributes(parent);
        if (flags == INVALID_FILE_ATTRIBUTES || (flags & FILE_ATTRIBUTE_REPARSE_POINT)) return false;
    }
    return true;
}
// 包含元数据路径的所有祖先也必须是普通目录。
static int PathKind(const std::wstring& path) {
    const DWORD flags = JobsShortcutTarget::FileAttributes(path);
    if (flags == INVALID_FILE_ATTRIBUTES) {
        const DWORD error = GetLastError();
        return (error == ERROR_FILE_NOT_FOUND || error == ERROR_PATH_NOT_FOUND) ? -1 : 2;
    }
    const bool directory = (flags & FILE_ATTRIBUTE_DIRECTORY) != 0;
    if (!IsPlainPath(path, directory)) return 2;
    return directory ? 1 : 0;
}
static bool ReadMetadata(const std::wstring& path, std::wstring& output) {
    WIN32_FILE_ATTRIBUTE_DATA data;
    if (PathKind(path) != 0 || !GetFileAttributesExW(FileSystemPath(path).c_str(), GetFileExInfoStandard, &data) || data.nFileSizeHigh || data.nFileSizeLow > 8192) return false;
    const auto full = FileSystemPath(path);
    HANDLE file = CreateFileW(full.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
        nullptr, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
    if (file == INVALID_HANDLE_VALUE) return false;
    std::unique_ptr<void, decltype(&CloseHandle)> cleanup(file, CloseHandle);
    std::string bytes(data.nFileSizeLow, 0);
    DWORD read = 0;
    if (bytes.empty() || !ReadFile(file, &bytes[0], data.nFileSizeLow, &read, nullptr) || read != data.nFileSizeLow) return false;
    const int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, bytes.data(), static_cast<int>(bytes.size()), nullptr, 0);
    if (count <= 0) return false;
    output.resize(count);
    return MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, bytes.data(), static_cast<int>(bytes.size()), &output[0], count) == count;
}
static std::wstring Absolute(const std::wstring& path) {
    if (path.empty() || PathIsUNCW(path.c_str())) return L"";
    std::vector<wchar_t> buffer(32768);
    const DWORD length = GetFullPathNameW(path.c_str(), static_cast<DWORD>(buffer.size()), buffer.data(), nullptr);
    if (!length || length >= buffer.size()) return L"";
    const std::wstring result(buffer.data());
    const int drive = PathGetDriveNumberW(result.c_str());
    if (drive < 0) return L"";
    const wchar_t root[] = { static_cast<wchar_t>(L'A' + drive), L':', L'\\', 0 };
    return GetDriveTypeW(root) == DRIVE_REMOTE ? L"" : result;
}


static JobsGitEmptyCommitPusher::Target Snapshot(const std::wstring& path) {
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
    JobsGitEmptyCommitPusher::Target offered;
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
        if (!JobsGitEmptyCommitPusher::IsActiveRegistration(moduleHandle)) return S_OK;
        auto target = JobsGitEmptyCommitPusher::Candidate(folder, Snapshot, {PathKind, ReadMetadata, Absolute});
        if (target.path.empty()) return S_OK;
        title = JobsGitEmptyCommitPusher::MenuTitle(JobsGitEmptyCommitPusher::PreferredLanguage());
        if (!JobsGitEmptyCommitPusher::InsertPush(menu, position, first, title)) return S_OK;
        offered = std::move(target);
        return MAKE_HRESULT(SEVERITY_SUCCESS, 0, 1);
    } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }
      catch (...) { return E_FAIL; }

    HRESULT STDMETHODCALLTYPE InvokeCommand(CMINVOKECOMMANDINFO* info) override try {
        if (!info || offered.path.empty() || info->lpVerb != nullptr) return E_INVALIDARG;
        if (!JobsGitEmptyCommitPusher::IsActiveRegistration(moduleHandle)) return E_ACCESSDENIED;
        const auto target = JobsGitEmptyCommitPusher::Candidate(folder, Snapshot, {PathKind, ReadMetadata, Absolute});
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
    if (!IsEqualCLSID(clsid, CLSID_JobsGitEmptyCommitPusher)) return CLASS_E_CLASSNOTAVAILABLE;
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
