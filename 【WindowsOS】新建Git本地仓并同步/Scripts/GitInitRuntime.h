// GitInitRuntime.h | JobsGitInitializer
// Created by Jobs on 2026年12月21日，星期一.
#pragma once
#include <regex>
#include <memory>

namespace JobsGitInitializer {
// Cached COM instances must stop acting after uninstall or another release takes ownership.
inline bool IsActiveRegistration(HMODULE module) {
    std::vector<wchar_t> current(32768), registered(32768);
    const DWORD length = GetModuleFileNameW(module, current.data(), static_cast<DWORD>(current.size()));
    if (!length || length >= current.size()) return false;
    DWORD size = static_cast<DWORD>(registered.size() * sizeof(wchar_t));
    const LSTATUS result = RegGetValueW(HKEY_CURRENT_USER,
        L"Software\\Classes\\CLSID\\{9CCA7BD0-BC53-4706-BD4F-FB759E7B3931}\\InprocServer32",
        nullptr, RRF_RT_REG_SZ, nullptr, registered.data(), &size);
    return result == ERROR_SUCCESS && _wcsicmp(current.data(), registered.data()) == 0;
}
// Read only the small current-user preference file, never arbitrary registry or environment data.
inline std::wstring PreferredLanguage() {
    std::wstring language;
    PWSTR local = nullptr;
    if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_LocalAppData, KF_FLAG_DONT_VERIFY, nullptr, &local))) {
        const std::wstring path = std::wstring(local) + L"\\Jobs\\WindowsExtension\\panel-preferences.json";
        CoTaskMemFree(local);
        std::unique_ptr<void, decltype(&CloseHandle)> file(CreateFileW(path.c_str(), GENERIC_READ,
            FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr, OPEN_EXISTING,
            FILE_FLAG_OPEN_REPARSE_POINT, nullptr), CloseHandle);
        if (file.get() == INVALID_HANDLE_VALUE) file.release();
        if (file) {
            LARGE_INTEGER size = {};
            if (GetFileSizeEx(file.get(), &size) && size.QuadPart > 0 && size.QuadPart < 16384) {
                std::vector<char> data(static_cast<size_t>(size.QuadPart));
                DWORD read = 0;
                if (ReadFile(file.get(), data.data(), static_cast<DWORD>(data.size()), &read, nullptr) && read == data.size()) {
                    const int count = MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, data.data(), read, nullptr, 0);
                    if (count > 0) {
                        std::wstring json(count, L'\0');
                        MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, data.data(), read, &json[0], count);
                        std::wsmatch match;
                        const std::wregex field(L"\"Language\"\\s*:\\s*\"([A-Za-z-]+)\"");
                        if (std::regex_search(json, match, field)) language = match[1];
                    }
                }
            }
        }
    }
    if (language.empty() || language == L"system") {
        wchar_t locale[LOCALE_NAME_MAX_LENGTH] = {};
        if (LCIDToLocaleName(MAKELCID(GetUserDefaultUILanguage(), SORT_DEFAULT), locale, LOCALE_NAME_MAX_LENGTH, 0)) language = locale;
    }
    return language;
}

inline const wchar_t* MenuTitle(const std::wstring& language) {
    struct Entry { const wchar_t* locale; const wchar_t* title; };
    static const Entry entries[] = {
        {L"zh-Hans", L"🌱 新建Git本地仓并同步"},
        {L"zh-Hant", L"🌱 新建 Git 本機儲存庫並同步"},
        {L"en", L"🌱 Create and sync a local Git repository"},
        {L"bo", L"🌱 རང་སའི་ Git མཛོད་གསར་བཟོ་དང་མཉམ་འགྲོས།"},
        {L"ja", L"🌱 ローカル Git リポジトリを作成して同期"},
        {L"fr", L"🌱 Créer et synchroniser un dépôt Git local"},
        {L"es", L"🌱 Crear y sincronizar un repositorio Git local"},
        {L"de", L"🌱 Lokales Git-Repository erstellen und synchronisieren"},
        {L"ru", L"🌱 Создать и синхронизировать локальный репозиторий Git"},
        {L"ko", L"🌱 로컬 Git 저장소 생성 및 동기화"},
    };
    if (language.find(L"zh") == 0) {
        const bool traditional = language.find(L"Hant") != std::wstring::npos ||
            language.find(L"TW") != std::wstring::npos || language.find(L"HK") != std::wstring::npos ||
            language.find(L"MO") != std::wstring::npos;
        return entries[traditional ? 1 : 0].title;
    }
    for (const auto& entry : entries) {
        if (language == entry.locale || language.find(std::wstring(entry.locale) + L"-") == 0) return entry.title;
    }
    return entries[2].title;
}
}
