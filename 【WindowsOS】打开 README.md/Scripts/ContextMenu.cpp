// ContextMenu.cpp | JobsReadmeOpener
// Created by Jobs on 2026年12月15日，星期二.
// Explorer resolves the folder once. Only the direct child is checked at display and invocation.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#ifndef _WIN32_WINNT
#define _WIN32_WINNT 0x0602
#endif
#include <windows.h>
#include <shlobj.h>
#include <shellapi.h>
#include <atomic>
#include <new>
#include <vector>
#include <string>
#include "ReadmeTarget.h"
#include "ReadmeRuntime.h"
#include "ShortcutTarget.h"

const CLSID CLSID_JobsReadmeOpener = {0x1ef7d3df,0x13fd,0x47d5,{0x8d,0x11,0xdc,0x11,0x41,0x6a,0x92,0x44}};
static HMODULE moduleHandle;
static std::atomic<long> objects(0);

static bool IsFolder(const std::wstring& path) {
    const DWORD flags = JobsShortcutTarget::FileAttributes(path);
    return flags != INVALID_FILE_ATTRIBUTES && (flags & FILE_ATTRIBUTE_DIRECTORY) &&
           !(flags & (FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_DEVICE));
}

static JobsReadmeOpener::Target Snapshot(const std::wstring& path) {
    std::wstring full = path;
    if (full.size() >= MAX_PATH && full.compare(0, 4, L"\\\\?\\") != 0) {
        full = JobsShortcutTarget::HasDriveRoot(full) ? L"\\\\?\\" + full : L"\\\\?\\UNC\\" + full.substr(2);
    }
    HANDLE file = CreateFileW(full.c_str(), FILE_READ_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE |
        FILE_SHARE_DELETE, nullptr, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT, nullptr);
    if (file == INVALID_HANDLE_VALUE) return {};
    std::unique_ptr<void, decltype(&CloseHandle)> cleanup(file, CloseHandle);
    BY_HANDLE_FILE_INFORMATION info{};
    if (GetFileType(file) != FILE_TYPE_DISK || !GetFileInformationByHandle(file, &info) ||
        (info.dwFileAttributes & (FILE_ATTRIBUTE_DIRECTORY | FILE_ATTRIBUTE_REPARSE_POINT | FILE_ATTRIBUTE_DEVICE))) return {};
    const auto index = (static_cast<std::uint64_t>(info.nFileIndexHigh) << 32) | info.nFileIndexLow;
    return {path, info.dwVolumeSerialNumber, index};
}

class Menu final : public IShellExtInit, public IContextMenu {
    std::atomic<ULONG> references;
    std::wstring folder;
    JobsReadmeOpener::Target offered;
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
    HRESULT STDMETHODCALLTYPE Initialize(PCIDLIST_ABSOLUTE parent, IDataObject* selection, HKEY) override try {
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
        } else {
            if (!parent || ILIsEmpty(parent)) return S_OK;
            std::vector<wchar_t> buffer(32768);
            if (!SHGetPathFromIDListEx(parent, buffer.data(), static_cast<DWORD>(buffer.size()), GPFIDL_DEFAULT)) return S_OK;
            path.assign(buffer.data());
            PWSTR desktop = nullptr;
            if (FAILED(SHGetKnownFolderPath(FOLDERID_Desktop, KF_FLAG_DONT_VERIFY, nullptr, &desktop))) return S_OK;
            std::unique_ptr<wchar_t, decltype(&CoTaskMemFree)> cleanup(desktop, CoTaskMemFree);
            if (JobsShortcutTarget::SamePath(path, desktop)) return S_OK;
        }
        if (JobsShortcutTarget::IsAbsoluteFilePath(path)) folder = std::move(path);
        return S_OK;
    } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }
      catch (...) { return E_FAIL; }

    HRESULT STDMETHODCALLTYPE QueryContextMenu(HMENU menu, UINT position, UINT first, UINT last, UINT flags) override try {
        offered = {};
        if ((flags & CMF_DEFAULTONLY) || first > last || folder.empty()) return S_OK;
        if (!JobsReadmeOpener::IsActiveRegistration(moduleHandle)) return S_OK;
        auto target = JobsReadmeOpener::DirectReadme(folder, IsFolder, Snapshot);
        if (target.path.empty()) return S_OK;
        const auto title = JobsReadmeOpener::MenuTitle(JobsReadmeOpener::PreferredLanguage());
        if (!InsertMenuW(menu, position, MF_BYPOSITION | MF_STRING, first, title)) return E_FAIL;
        offered = std::move(target);
        return MAKE_HRESULT(SEVERITY_SUCCESS, 0, 1);
    } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }
      catch (...) { return E_FAIL; }

    HRESULT STDMETHODCALLTYPE InvokeCommand(CMINVOKECOMMANDINFO* info) override try {
        if (!info || offered.path.empty() || info->lpVerb != nullptr) return E_INVALIDARG;
        if (!JobsReadmeOpener::IsActiveRegistration(moduleHandle)) return E_ACCESSDENIED;
        const auto target = JobsReadmeOpener::DirectReadme(folder, IsFolder, Snapshot);
        if (!offered.Matches(target)) return HRESULT_FROM_WIN32(ERROR_FILE_NOT_FOUND);

        SHELLEXECUTEINFOW open{};
        open.cbSize = sizeof(open);
        open.hwnd = info->hwnd;
        open.lpVerb = L"open";
        open.lpFile = target.path.c_str();
        open.nShow = SW_SHOWNORMAL;
        if (ShellExecuteExW(&open)) return S_OK;
        const DWORD error = GetLastError();
        return error ? HRESULT_FROM_WIN32(error) : E_FAIL;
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
    if (!IsEqualCLSID(clsid, CLSID_JobsReadmeOpener)) return CLASS_E_CLASSNOTAVAILABLE;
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
