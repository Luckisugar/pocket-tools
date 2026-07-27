# Common keyboard layouts (KLID) and language tags for the picker.
# Input method tip format: <langHex>:<klid> e.g. 0409:00000416

$script:WinKBLang_LayoutCatalog = @(
    [pscustomobject]@{ Id = '00000409'; Name = 'US (QWERTY)';              Short = 'US' }
    [pscustomobject]@{ Id = '00020409'; Name = 'US International';          Short = 'US-Intl' }
    [pscustomobject]@{ Id = '00000416'; Name = 'Portuguese (Brazil)';      Short = 'PT-BR' }
    [pscustomobject]@{ Id = '00010416'; Name = 'Portuguese (Brazil ABNT2)'; Short = 'ABNT2' }
    [pscustomobject]@{ Id = '00000816'; Name = 'Portuguese (Portugal)';    Short = 'PT-PT' }
    [pscustomobject]@{ Id = '0000040C'; Name = 'French';                    Short = 'FR' }
    [pscustomobject]@{ Id = '00000407'; Name = 'German';                    Short = 'DE' }
    [pscustomobject]@{ Id = '0000040A'; Name = 'Spanish';                   Short = 'ES' }
    [pscustomobject]@{ Id = '0000080A'; Name = 'Spanish (Latin America)';  Short = 'ES-LATAM' }
    [pscustomobject]@{ Id = '00000410'; Name = 'Italian';                   Short = 'IT' }
    [pscustomobject]@{ Id = '00000419'; Name = 'Russian';                   Short = 'RU' }
    [pscustomobject]@{ Id = '00000411'; Name = 'Japanese';                  Short = 'JA' }
    [pscustomobject]@{ Id = '00000412'; Name = 'Korean';                    Short = 'KO' }
    [pscustomobject]@{ Id = '00000804'; Name = 'Chinese (Simplified)';     Short = 'ZH-CN' }
    [pscustomobject]@{ Id = '00000404'; Name = 'Chinese (Traditional)';    Short = 'ZH-TW' }
    [pscustomobject]@{ Id = '0000041F'; Name = 'Turkish Q';                Short = 'TR' }
    [pscustomobject]@{ Id = '00000413'; Name = 'Dutch';                     Short = 'NL' }
    [pscustomobject]@{ Id = '00000415'; Name = 'Polish (Programmers)';     Short = 'PL' }
)

$script:WinKBLang_LanguageCatalog = @(
    [pscustomobject]@{ Tag = 'en-US'; LcidHex = '0409'; Name = 'English (United States)' }
    [pscustomobject]@{ Tag = 'en-GB'; LcidHex = '0809'; Name = 'English (United Kingdom)' }
    [pscustomobject]@{ Tag = 'pt-BR'; LcidHex = '0416'; Name = 'Portuguese (Brazil)' }
    [pscustomobject]@{ Tag = 'pt-PT'; LcidHex = '0816'; Name = 'Portuguese (Portugal)' }
    [pscustomobject]@{ Tag = 'es-ES'; LcidHex = '0C0A'; Name = 'Spanish (Spain)' }
    [pscustomobject]@{ Tag = 'es-MX'; LcidHex = '080A'; Name = 'Spanish (Mexico)' }
    [pscustomobject]@{ Tag = 'fr-FR'; LcidHex = '040C'; Name = 'French (France)' }
    [pscustomobject]@{ Tag = 'de-DE'; LcidHex = '0407'; Name = 'German (Germany)' }
    [pscustomobject]@{ Tag = 'it-IT'; LcidHex = '0410'; Name = 'Italian (Italy)' }
    [pscustomobject]@{ Tag = 'ru-RU'; LcidHex = '0419'; Name = 'Russian (Russia)' }
    [pscustomobject]@{ Tag = 'ja-JP'; LcidHex = '0411'; Name = 'Japanese (Japan)' }
    [pscustomobject]@{ Tag = 'ko-KR'; LcidHex = '0412'; Name = 'Korean (Korea)' }
    [pscustomobject]@{ Tag = 'zh-CN'; LcidHex = '0804'; Name = 'Chinese (Simplified, China)' }
    [pscustomobject]@{ Tag = 'zh-TW'; LcidHex = '0404'; Name = 'Chinese (Traditional, Taiwan)' }
    [pscustomobject]@{ Tag = 'tr-TR'; LcidHex = '041F'; Name = 'Turkish (Turkey)' }
    [pscustomobject]@{ Tag = 'nl-NL'; LcidHex = '0413'; Name = 'Dutch (Netherlands)' }
    [pscustomobject]@{ Tag = 'pl-PL'; LcidHex = '0415'; Name = 'Polish (Poland)' }
)

function Get-WinKBLangLayoutCatalog {
    # Dedupe by Id (catalog may list PT-BR once for display)
    $script:WinKBLang_LayoutCatalog | Group-Object Id | ForEach-Object { $_.Group[0] } | Sort-Object Name
}

function Get-WinKBLangLanguageCatalog {
    $script:WinKBLang_LanguageCatalog | Sort-Object Name
}

function Get-WinKBLangLcidHexForTag {
    param([string]$LanguageTag)
    $hit = $script:WinKBLang_LanguageCatalog | Where-Object { $_.Tag -eq $LanguageTag } | Select-Object -First 1
    if ($hit) { return $hit.LcidHex }
    try {
        $ci = [System.Globalization.CultureInfo]::GetCultureInfo($LanguageTag)
        return ('{0:X4}' -f $ci.LCID)
    } catch {
        return '0409'
    }
}

# Default/native keyboard KLID Windows usually auto-attaches for a language.
# Used by the ghost cycle (temporarily add then remove that default to kill tray phantoms).
$script:WinKBLang_DefaultKeyboardByTag = @{
    'en-US' = '00000409'   # US QWERTY
    'en-GB' = '00000809'   # United Kingdom
    'en-AU' = '00000C09'
    'en-CA' = '00001009'
    'pt-BR' = '00000416'   # Portuguese (Brazil)
    'pt-PT' = '00000816'   # Portuguese (Portugal)
    'es-ES' = '0000040A'
    'es-MX' = '0000080A'
    'fr-FR' = '0000040C'
    'fr-CA' = '00000C0C'
    'de-DE' = '00000407'
    'it-IT' = '00000410'
    'ru-RU' = '00000419'
    'ja-JP' = '00000411'
    'ko-KR' = '00000412'
    'zh-CN' = '00000804'
    'zh-TW' = '00000404'
    'tr-TR' = '0000041F'
    'nl-NL' = '00000413'
    'pl-PL' = '00000415'
    'sv-SE' = '0000041D'
    'nb-NO' = '00000414'
    'da-DK' = '00000406'
    'fi-FI' = '0000040B'
    'cs-CZ' = '00000405'
    'hu-HU' = '0000040E'
    'ro-RO' = '00000418'
    'uk-UA' = '00000422'
    'ar-SA' = '00000401'
    'he-IL' = '0000040D'
    'th-TH' = '0000041E'
    'vi-VN' = '0000042A'
    'id-ID' = '00000421'
    'hi-IN' = '00000439'
}

function Get-WinKBLangDefaultKeyboardLayoutId {
    <#
      Default keyboard Windows tends to attach for a language tag.
      Fallback: pad culture LCID to 8 hex digits (e.g. 0816 -> 00000816).
    #>
    param([Parameter(Mandatory = $true)][string]$LanguageTag)

    $tag = $LanguageTag.Trim()
    if ($script:WinKBLang_DefaultKeyboardByTag.ContainsKey($tag)) {
        return $script:WinKBLang_DefaultKeyboardByTag[$tag]
    }
    # Try language-only match (pt-PT missing but pt-* etc.) - exact catalog first
    $lcid = Get-WinKBLangLcidHexForTag -LanguageTag $tag
    if ($lcid -and $lcid -match '^[0-9A-Fa-f]{4}$') {
        return ('0000{0}' -f $lcid.ToUpperInvariant())
    }
    return '00000409'
}

function New-WinKBLangInputMethodTip {
    param(
        [string]$LanguageTag,
        [string]$KeyboardLayoutId
    )
    $lcid = Get-WinKBLangLcidHexForTag -LanguageTag $LanguageTag
    $klid = $KeyboardLayoutId.ToUpperInvariant()
    if ($klid -notmatch '^[0-9A-F]{8}$') {
        $klid = $klid.PadLeft(8, '0')
    }
    return ('{0}:{1}' -f $lcid.ToLowerInvariant(), $klid.ToLowerInvariant())
}

function Get-WinKBLangLayoutName {
    param([string]$KeyboardLayoutId)
    $id = $KeyboardLayoutId.ToUpperInvariant().PadLeft(8, '0')
    $hit = Get-WinKBLangLayoutCatalog | Where-Object { $_.Id -eq $id } | Select-Object -First 1
    if ($hit) { return $hit.Name }
    return $id
}

function Split-WinKBLangInputMethodTip {
    param([string]$Tip)
    if ($Tip -match '^([0-9A-Fa-f]{4}):([0-9A-Fa-f]{8})$') {
        return [pscustomobject]@{ LangHex = $Matches[1].ToUpperInvariant(); Klid = $Matches[2].ToUpperInvariant() }
    }
    return $null
}
