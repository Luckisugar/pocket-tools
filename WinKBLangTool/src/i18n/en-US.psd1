# WinKBLang UI strings - English
# Structure ready for additional languages (e.g. pt-BR.psd1 later).
@{
    AppTitle              = 'WinKBLang'
    AppSubtitle           = 'Windows 11 keyboard & language layout tool'

    # Tabs / sections
    SectionPreflight      = 'Preflight'
    SectionStatus         = 'Status'
    SectionDiagnose       = 'Diagnose'
    SectionGoal           = 'Goal'
    SectionLayout         = 'Language and keyboard'
    SectionOptions        = 'Options'
    SectionActions        = 'Actions'
    SectionLog            = 'Log'
    SectionTerminal       = 'Terminal'

    # Preflight
    PreflightPass         = 'OK'
    PreflightWarn         = 'Warning'
    PreflightFail         = 'Failed'
    PreflightOs           = 'Operating system'
    PreflightPs           = 'PowerShell'
    PreflightAdmin        = 'Administrator rights'
    PreflightAdminYes     = 'Running elevated'
    PreflightAdminNo      = 'Not elevated (UAC will be requested if needed)'
    PreflightLangApi      = 'Language list API'

    # Status / last apply
    LastApplyNone         = 'No prior apply in this folder (last-apply.txt missing).'
    LastApplyStillGood    = 'Last apply still in effect.'
    LastApplyDrifted      = 'System no longer matches last apply - Windows may have changed something.'
    LastApplyWhen         = 'Last apply'

    # Goals
    GoalSingle            = 'Lock one language + one keyboard'
    GoalMulti             = 'Lock multiple layouts (allowlist)'
    GoalHotkeysOnly       = 'Hotkeys only (no layout change)'
    GoalRestore           = 'Restore from backup'
    GoalWindowsDefault    = 'Windows defaults (auto-detect)'
    MsgWinDefaultConfirm  = 'Soft-reset keyboard/language toward detected Windows defaults? No force. Login-session fixes (if needed) are offered separately.'
    MsgWinDefaultHeavy    = 'Some login-session settings still need Administrator to change. This can affect the keyboard list at the login screen. Continue with elevated force for those items only?'

    # Options
    OptDisableHotkeys     = 'Disable layout hotkeys (Win+Space)'
    OptFixDefault         = 'Fix login preload (.DEFAULT) - needs Admin'
    OptClearSubstitutes   = 'Clear keyboard Substitutes'
    OptHideIndicator      = 'Hide input indicator (cosmetic only)'
    OptPurgeTray          = 'Purge tray ghost on Apply'
    TipDisableHotkeys     = 'Turns off Windows shortcuts that switch language/layout (Win+Space, Alt+Shift style). Stops accidental flips while typing. Does not remove keyboards by itself - it only disables the hotkeys.'
    TipFixDefault         = 'Also cleans the LOGIN-session keyboard list (.DEFAULT registry). That list can re-seed the US (or other) ghost after reboot. Needs Administrator (use Run as Admin). Without this, your user layout can look fixed until the next login re-injects ghosts.'
    TipClearSubstitutes   = 'Clears keyboard "Substitutes" remaps in the registry. Windows sometimes maps US to another layout under the hood, which confuses the tray. Recommended ON for a clean lock.'
    TipHideIndicator      = 'COSMETIC ONLY. Hides the ENG/language badge on the taskbar. Does NOT remove or change any keyboard layouts. If Windows re-adds a second layout later (like the US ghost), you may not notice because the badge is hidden. Uncheck this if you want to see the tray switcher when something goes wrong.'
    TipPurgeTray          = 'REAL fix for dual tray layouts. On Apply: temporarily re-adds the language default keyboard (e.g. US under en-US), then removes it again - the same manual Settings trick. Leaves only the keyboards you selected. Uncheck only if you do not want that cycle.'

    # Buttons
    BtnRefreshDiagnose    = 'Re-diagnose'
    BtnClearTerminal      = 'Clear'
    BtnCollapseTerm       = 'Collapse'
    BtnExpandTerm         = 'Expand'
    BtnPreview            = 'Preview'
    BtnApply              = 'Apply'
    BtnVerify             = 'Verify'
    BtnOpenBackupFolder   = 'Backups'
    BtnLoadPreset         = 'Load'
    BtnSavePreset         = 'Save'
    BtnClearLog           = 'Clear log'
    BtnElevate            = '[Admin] Run as Admin'
    BtnElevated           = '[Admin] Elevated OK'
    BtnShowTerminal       = '>>  Show Terminal'

    # Messages
    MsgSelectLayout       = 'Pick a language and keyboard layout.'
    MsgSelectAtLeastOne   = 'Select at least one layout for the allowlist.'
    MsgPreviewTitle       = 'Preview'
    MsgApplyConfirm       = 'Apply these changes to Windows? A backup will be saved first.'
    MsgApplyDone          = 'Apply finished. Run Verify if the language bar still looks wrong.'
    MsgBackupSaved        = 'Backup saved'
    MsgNeedAdmin          = 'Administrator rights required for .DEFAULT. Approve UAC when prompted, or use Run as Admin for the whole app.'
    MsgSoftRefresh        = 'Soft refresh attempted (no reboot).'
    MsgSuggestSignOut     = 'Suggestion: sign out and back in if the taskbar still shows a ghost layout.'
    MsgSuggestReboot      = 'Last resort: reboot only if sign-out did not help.'
    MsgDisplayLangWarn    = 'If Windows Display Language changed, it takes effect after the next sign-in.'
    MsgChildUacNote       = 'Note: a one-shot UAC for .DEFAULT does not elevate this window. Use Run as Admin for full elevation.'
    MsgSavePresetTitle    = 'Save preset'
    MsgSavePresetPrompt   = 'Preset file name (no path, .json added automatically):'
    MsgSavePresetDone     = 'Preset saved'
    MsgElevateRestart     = 'Restarting WinKBLang elevated. Close this window if a new one opened.'
    MsgError              = 'Error'
    MsgDone               = 'Done'
    MsgStarting           = 'Starting...'
    MsgNothingDone        = 'Nothing was changed'
    MsgApplyFinishedTitle = 'WinKBLang - Apply'
    MsgApplyDoneBody      = "Done.`n`nSee Terminal for details."
    MsgApplyDoneDefaults  = "Done.`n`nWindows defaults soft-reset applied:`n{0}`n`nSee Terminal for details."
    MsgNothingDoneBody    = "Nothing was changed (or Apply failed).`n`n{0}`n`nSee Terminal for details."
    MsgNothingDoneError   = "Nothing was changed.`n`nError: {0}`n`nSee Terminal for details."
    MsgCustomUnsaved      = 'Custom (unsaved) - form differs from last preset / not saved as preset.'
    MsgCustomUnsavedShort = 'Custom (unsaved).'
    MsgTerminalCleared    = 'Terminal cleared.'
    MsgNotAdminHint       = 'Not admin (optional: top-right for .DEFAULT fixes).'
    MsgReady              = 'WinKBLang v{0} ready.'
    MsgPresetNone         = 'Preset: (None) - form left as-is.'
    MsgNoPreset           = 'No preset selected.'
    MsgWinDefReady        = 'Windows defaults ready: {0}'
    MsgWinDefDetectApply  = 'Windows defaults preset loaded - detect on Apply.'
    MsgApplying           = 'Applying...'
    MsgResettingDefaults  = 'Resetting toward Windows defaults...'
    MsgVerifying          = 'Verifying + soft refresh...'
    MsgVerifyOk           = 'Verify OK - plan + tray health clean.'
    MsgVerifyWarn         = 'Verify: plan matches API, tray health has warnings.'
    MsgVerifyMismatch     = 'Verify: mismatch remains. See Terminal.'
    MsgPreflightFail      = 'Preflight failed - fix blocking issues before applying.'
    MsgHeavyForceTitle    = 'Admin force required'
    MsgLangPickerTitle    = 'WinKBLang - Language / Idioma'
    MsgLangPickerBody     = "Choose UI language / Escolha o idioma da interface:`n`nYes = Portugues (Brasil)`nNo = English (United States)"
    CreditLine            = 'v{0}  |  credit: github.com/Luckisugar'

    # Columns / labels
    LblLanguage           = 'Language'
    LblKeyboard           = 'Keyboard layout'
    LblAllowlist          = 'Allowlist (checked = keep)'
    LblPreset             = 'Preset'
    LblLiveState          = 'Live system'
    LblPlanned            = 'Planned'

    # Misc
    NotAvailable          = 'n/a'
    Yes                   = 'Yes'
    No                    = 'No'
}
