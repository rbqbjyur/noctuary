# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# Functions of noctuary, read by noctuary.ps1; not a script to run.

# Stage 3: 3-evaluator/forms

# Stage 2: 5-csv
# The timeline's columns, in order (ADR 0011).
$TimelineColumns = @(
    'Time (UTC)', 'Time (host local)', 'Criticality', 'Host', 'Account', 'Attribution', 'Tactics'
    'Descriptor', 'Details', 'Techniques', 'Indicator match', 'Caveats', 'Time label', 'Source'
)

# The most characters of the field's label in the name of a long value's file
# ($LongValueLength).
$ValueFileLabelLength = 60

# What Details calls a field's value, in an analyst's words (ADR 0011): Label
# for Field of each of RecordKinds; of '', any kind that has no row of its
# own. A field of no row keeps its own name.
$FieldLabels = @(
    @{ Label = 'Access rights requested'; Field = 'AccessList'; RecordKinds = @('Security 4656', 'Security 5145') }
    @{ Label = 'Access rights used'; Field = 'AccessList'; RecordKinds = @('Security 4662', 'Security 4663') }
    @{ Label = 'Access mask'; Field = 'AccessMask'; RecordKinds = @('Security 4656', 'Security 4662', 'Security 4663') }
    @{ Label = 'Requested access mask'; Field = 'AccessMask'; RecordKinds = @('Security 4674') }
    @{ Label = 'Access check results'; Field = 'AccessReason'; RecordKinds = @('Security 4656', 'Security 5145') }
    @{ Label = 'Session account domain'; Field = 'AccountDomain'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Account expires'; Field = 'AccountExpires'; RecordKinds = @('Security 4720', 'Security 4738', 'Security 4741', 'Security 4742') }
    @{ Label = 'Runs as'; Field = 'AccountName'; RecordKinds = @('System 7045') }
    @{ Label = 'Session account'; Field = 'AccountName'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Action attempted'; Field = 'Action Name'; RecordKinds = @('Defender 1118', 'Defender 1119') }
    @{ Label = 'Action taken'; Field = 'Action Name'; RecordKinds = @('Defender 1117') }
    @{ Label = 'Task action'; Field = 'ActionName'; RecordKinds = @('TaskScheduler 200', 'TaskScheduler 201', 'TaskScheduler 202', 'TaskScheduler 203') }
    @{ Label = 'Network adapter'; Field = 'Adapter'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Additional actions'; Field = 'Additional Actions String'; RecordKinds = @('Defender 1117') }
    @{ Label = 'Service add status'; Field = 'AddServiceID/AddServiceStatus'; RecordKinds = @('UserPnp 20003') }
    @{ Label = 'Device instance ID'; Field = 'AddServiceID/DeviceInstanceID'; RecordKinds = @('UserPnp 20003') }
    @{ Label = 'Driver file name'; Field = 'AddServiceID/DriverFileName'; RecordKinds = @('UserPnp 20003') }
    @{ Label = 'Service name'; Field = 'AddServiceID/ServiceName'; RecordKinds = @('UserPnp 20003') }
    @{ Label = 'Destination address'; Field = 'Address'; RecordKinds = @('SMBClient 30803') }
    @{ Label = 'Allowed to delegate to'; Field = 'AllowedToDelegateTo'; RecordKinds = @('Security 4738', 'Security 4742') }
    @{ Label = 'Program name'; Field = 'AppName'; RecordKinds = @('Application Error 1000', 'Application Hang 1002') }
    @{ Label = 'Program path'; Field = 'AppPath'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Process path'; Field = 'Application'; RecordKinds = @(
        'Security 5031', 'Security 5152', 'Security 5154', 'Security 5155', 'Security 5156', 'Security 5157', 'Security 5158', 'Security 5159'
    ) }
    @{ Label = 'Archived by Sysmon'; Field = 'Archived'; RecordKinds = @('Sysmon 23') }
    @{ Label = 'Modified attribute'; Field = 'AttributeLDAPDisplayName'; RecordKinds = @('Security 5136') }
    @{ Label = 'Value added or deleted'; Field = 'AttributeValue'; RecordKinds = @('Security 5136') }
    @{ Label = 'Audit policy changes'; Field = 'AuditPolicyChanges'; RecordKinds = @('Security 4719') }
    @{ Label = 'Authentication algorithm'; Field = 'Auth'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Authentication algorithm'; Field = 'AuthenticationAlgorithm'; RecordKinds = @('WLAN-AutoConfig 8001') }
    @{ Label = 'Authentication package'; Field = 'AuthenticationPackage'; RecordKinds = @('Security 4649') }
    @{ Label = 'Authentication package'; Field = 'AuthenticationPackageName'; RecordKinds = @('Security 4624', 'Security 4625') }
    @{ Label = 'Authentication failure message'; Field = 'authFailureMessage'; RecordKinds = @('WinRM 161') }
    @{ Label = 'Host last known running'; Field = 'Binary'; RecordKinds = @('EventLog 6008') }
    @{ Label = 'Two GUIDs, as bytes'; Field = 'Binary'; RecordKinds = @('MsiInstaller 1022') }
    @{ Label = 'Product code, as bytes'; Field = 'Binary'; RecordKinds = @('MsiInstaller 11707') }
    @{ Label = 'Boot type'; Field = 'BootType'; RecordKinds = @('Kernel-Boot 27') }
    @{ Label = 'Host last known running, the host''s local time'; Field = 'Data'; RecordKinds = @('EventLog 6008') }
    @{ Label = 'Boot mode'; Field = 'BootMode'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Wireless network type'; Field = 'BSSType'; RecordKinds = @(
        'WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003', 'WLAN-AutoConfig 11000'
    ) }
    @{ Label = 'Bug check code'; Field = 'BugcheckCode'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Bug check parameter 1'; Field = 'BugcheckParameter1'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Bug check parameter 2'; Field = 'BugcheckParameter2'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Bug check parameter 3'; Field = 'BugcheckParameter3'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Bug check parameter 4'; Field = 'BugcheckParameter4'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Servicing base build'; Field = 'BuildVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Process path'; Field = 'CallerProcessName'; RecordKinds = @('Security 4798', 'Security 4799') }
    @{ Label = 'Call trace'; Field = 'CallTrace'; RecordKinds = @('Sysmon 10') }
    @{ Label = 'Threat category'; Field = 'Category Name'; RecordKinds = @(
        'Defender 1006', 'Defender 1007', 'Defender 1015', 'Defender 1116', 'Defender 1117'
    ) }
    @{ Label = 'Audit category'; Field = 'CategoryId'; RecordKinds = @('Security 4719') }
    @{ Label = 'Tamper protection action'; Field = 'Changed Type'; RecordKinds = @('Defender 5013') }
    @{ Label = 'Encryption algorithm'; Field = 'Cipher'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Encryption algorithm'; Field = 'CipherAlgorithm'; RecordKinds = @('WLAN-AutoConfig 8001') }
    @{ Label = 'Device class GUID'; Field = 'ClassId'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Device class'; Field = 'ClassName'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Action attempted'; Field = 'Cleaning Action'; RecordKinds = @('Defender 1008') }
    @{ Label = 'Action taken'; Field = 'Cleaning Action'; RecordKinds = @('Defender 1007') }
    @{ Label = 'Source address'; Field = 'ClientAddress'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Source address and port'; Field = 'ClientIP'; RecordKinds = @('RdpCoreTS 131') }
    @{ Label = 'Source host'; Field = 'ClientName'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Hardware clock at change'; Field = 'CmosTime'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Program path (one of these, by file name only)'; Field = 'CandidatePath'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Command invocations'; Field = 'CommandInvocations'; RecordKinds = @('Windows PowerShell 800') }
    @{ Label = 'Command line'; Field = 'CommandLine'; RecordKinds = @('Security 4688', 'Sysmon 1', 'System Restore 8194') }
    @{ Label = 'Command'; Field = 'CommandName'; RecordKinds = @('PowerShell 4100') }
    @{ Label = 'Pipeline command'; Field = 'CommandLine'; RecordKinds = @('Windows PowerShell 800') }
    @{ Label = 'Compatible IDs'; Field = 'CompatibleIds'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Configuration file'; Field = 'Configuration'; RecordKinds = @('Sysmon 16') }
    @{ Label = 'Feature configuration'; Field = 'Configuration'; RecordKinds = @('Defender 5004') }
    @{ Label = 'Configuration file hash'; Field = 'ConfigurationFileHash'; RecordKinds = @('Sysmon 16') }
    @{ Label = 'Destination connection string'; Field = 'connection'; RecordKinds = @('WinRM 6') }
    @{ Label = 'Connection mode'; Field = 'ConnectionMode'; RecordKinds = @('WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003') }
    @{ Label = 'Connection name'; Field = 'ConnectionName'; RecordKinds = @('RdpCoreTS 65', 'RdpCoreTS 66') }
    @{ Label = 'Transport protocol'; Field = 'ConnectionType'; RecordKinds = @('SMBClient 30803') }
    @{ Label = 'Transport protocol'; Field = 'ConnType'; RecordKinds = @('RdpCoreTS 131') }
    @{ Label = 'Command name'; Field = 'CommandName'; RecordKinds = @('PowerShell 4103') }
    @{ Label = 'Command path'; Field = 'CommandPath'; RecordKinds = @('PowerShell 4103') }
    @{ Label = 'Command type'; Field = 'CommandType'; RecordKinds = @('PowerShell 4103') }
    @{ Label = 'Connected user'; Field = 'ConnectedUser'; RecordKinds = @('PowerShell 4103') }
    @{ Label = 'Contents'; Field = 'Contents'; RecordKinds = @('Sysmon 15') }
    @{ Label = 'Execution context'; Field = 'ContextInfo'; RecordKinds = @('PowerShell 4103') }
    @{ Label = 'Creation time given'; Field = 'CreationUtcTime'; RecordKinds = @('Sysmon 15') }
    @{ Label = 'File creation time'; Field = 'CreationUtcTime'; RecordKinds = @('Sysmon 11') }
    @{ Label = 'New creation time'; Field = 'CreationUtcTime'; RecordKinds = @('Sysmon 2') }
    @{ Label = 'Cryptographic algorithms'; Field = 'CryptoAlgorithms'; RecordKinds = @('Security 4694', 'Security 4695') }
    @{ Label = 'New engine version'; Field = 'Current Engine Version'; RecordKinds = @('Defender 2003') }
    @{ Label = 'New security intelligence version'; Field = 'Current security intelligence Version'; RecordKinds = @('Defender 2001') }
    @{ Label = 'New security intelligence version'; Field = 'Current Signature Version'; RecordKinds = @('Defender 2001') }
    @{ Label = 'Data description'; Field = 'DataDescription'; RecordKinds = @('Security 4694', 'Security 4695') }
    @{ Label = 'Restore point description'; Field = 'Description'; RecordKinds = @('System Restore 8194') }
    @{ Label = 'Destination address'; Field = 'DestAddress'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157') }
    @{ Label = 'Destination replication agent'; Field = 'DestinationDRA'; RecordKinds = @('Security 4929') }
    @{ Label = 'Destination host'; Field = 'DestinationHostname'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Destination address'; Field = 'DestinationIp'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Destination port'; Field = 'DestinationPort'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Destination port'; Field = 'DestPort'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157') }
    @{ Label = 'Registry value data'; Field = 'Details'; RecordKinds = @('Sysmon 13') }
    @{ Label = 'Detection time'; Field = 'Detection Time'; RecordKinds = @('Defender 1116', 'Defender 1117', 'Defender 1118', 'Defender 1119') }
    @{ Label = 'User given for detection'; Field = 'Detection User'; RecordKinds = @(
        'Defender 1116', 'Defender 1117', 'Defender 1118', 'Defender 1119'
    ) }
    @{ Label = 'Device read'; Field = 'Device'; RecordKinds = @('Sysmon 9') }
    @{ Label = 'Device description'; Field = 'DeviceDescription'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Interface GUID'; Field = 'DeviceGuid'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Device instance path'; Field = 'DeviceId'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Filter driver'; Field = 'DeviceName'; RecordKinds = @('FilterManager 6') }
    @{ Label = 'Direction'; Field = 'Direction'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157') }
    @{ Label = 'DNS host name'; Field = 'DnsHostName'; RecordKinds = @('Security 4741') }
    @{ Label = 'Domain given'; Field = 'Domain'; RecordKinds = @(
        'Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005', 'Defender 1006', 'Defender 1007', 'Defender 1008', 'Defender 1010'
        'Defender 1013'
    ) }
    @{ Label = 'Domain connected to'; Field = 'DomainName'; RecordKinds = @('RDPClient 1027') }
    @{ Label = 'Active Directory domain'; Field = 'DSName'; RecordKinds = @('Security 5141') }
    @{ Label = 'PowerShell engine version'; Field = 'EngineVersion'; RecordKinds = @(
        'PowerShell 4103', 'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'Error code'; Field = 'Error Code'; RecordKinds = @(
        'Defender 1005', 'Defender 1008', 'Defender 1010', 'Defender 1118', 'Defender 1119', 'Defender 2001', 'Defender 2003', 'Defender 2004'
        'Defender 3002'
    ) }
    @{ Label = 'Error description'; Field = 'Error Description'; RecordKinds = @(
        'Defender 1005', 'Defender 1008', 'Defender 1010', 'Defender 1118', 'Defender 1119', 'Defender 2001', 'Defender 2003', 'Defender 2004'
        'Defender 3002'
    ) }
    @{ Label = 'Error code'; Field = 'errorCode'; RecordKinds = @('WinRM 142') }
    @{ Label = 'Diagnosis text'; Field = 'EventDescription'; RecordKinds = @('Diagnostics-Networking 6100') }
    @{ Label = 'Event name'; Field = 'EventName'; RecordKinds = @('Windows Error Reporting 1001') }
    @{ Label = 'Source address'; Field = 'EventXML/Address'; RecordKinds = @(
        'LocalSessionManager 21', 'LocalSessionManager 22', 'LocalSessionManager 24', 'LocalSessionManager 25'
    ) }
    @{ Label = 'Listener name'; Field = 'EventXML/listenerName'; RecordKinds = @('RemoteConnectionManager 261') }
    @{ Label = 'Target account'; Field = 'EventXML/Param1'; RecordKinds = @('RemoteConnectionManager 1149') }
    @{ Label = 'Target account domain'; Field = 'EventXML/Param2'; RecordKinds = @('RemoteConnectionManager 1149') }
    @{ Label = 'Source address'; Field = 'EventXML/Param3'; RecordKinds = @('RemoteConnectionManager 1149') }
    @{ Label = 'Source address'; Field = 'IPString'; RecordKinds = @('RdpCoreTS 140') }
    @{ Label = 'Disconnect reason code'; Field = 'EventXML/Reason'; RecordKinds = @('LocalSessionManager 40') }
    @{ Label = 'Session ID'; Field = 'EventXML/Session'; RecordKinds = @('LocalSessionManager 40') }
    @{ Label = 'Session ID'; Field = 'EventXML/SessionID'; RecordKinds = @(
        'LocalSessionManager 21', 'LocalSessionManager 22', 'LocalSessionManager 23', 'LocalSessionManager 24', 'LocalSessionManager 25'
        'LocalSessionManager 41'
    ) }
    @{ Label = 'Session ID'; Field = 'EventXML/TargetSession'; RecordKinds = @('LocalSessionManager 39') }
    @{ Label = 'Logged-off account'; Field = 'EventXML/User'; RecordKinds = @('LocalSessionManager 23') }
    @{ Label = 'Logged-on account'; Field = 'EventXML/User'; RecordKinds = @(
        'LocalSessionManager 21', 'LocalSessionManager 22', 'LocalSessionManager 41'
    ) }
    @{ Label = 'Session account'; Field = 'EventXML/User'; RecordKinds = @('LocalSessionManager 24', 'LocalSessionManager 25') }
    @{ Label = 'Exception code'; Field = 'ExceptionCode'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Program name'; Field = 'ExecutableName'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Program path'; Field = 'ExeFileName'; RecordKinds = @('Application Hang 1002') }
    @{ Label = 'Status code'; Field = 'FailureId'; RecordKinds = @('Security 4693') }
    @{ Label = 'Failure reason'; Field = 'FailureReason'; RecordKinds = @('WLAN-AutoConfig 8002') }
    @{ Label = 'Status code'; Field = 'FailureReason'; RecordKinds = @('Security 4692', 'Security 4694', 'Security 4695') }
    @{ Label = 'Protection feature'; Field = 'Feature Name'; RecordKinds = @('Defender 3002', 'Defender 5004') }
    @{ Label = 'Program path'; Field = 'FullPath'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Access mask'; Field = 'GrantedAccess'; RecordKinds = @('Sysmon 10') }
    @{ Label = 'Handle ID'; Field = 'HandleId'; RecordKinds = @('Security 4660') }
    @{ Label = 'Kind of hang'; Field = 'HangType'; RecordKinds = @('Application Hang 1002') }
    @{ Label = 'Hardware IDs'; Field = 'HardwareIds'; RecordKinds = @('Security 6422', 'Security 6423') }
    @{ Label = 'Hashes'; Field = 'Hash'; RecordKinds = @('Sysmon 15') }
    @{ Label = 'Driver hashes'; Field = 'Hashes'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'File hashes'; Field = 'Hashes'; RecordKinds = @('Sysmon 23', 'Sysmon 26') }
    @{ Label = 'Module hashes'; Field = 'Hashes'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Process file hashes'; Field = 'Hashes'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Record header process ID'; Field = 'Header/ProcessId'; RecordKinds = @('') }
    @{ Label = 'Acting account SID'; Field = 'Header/UserId'; RecordKinds = @('Kernel-General 1', 'System 104', 'System 7045') }
    @{ Label = 'Record header user SID'; Field = 'Header/UserId'; RecordKinds = @('') }
    @{ Label = 'Helper class name'; Field = 'HelperClassName'; RecordKinds = @('Diagnostics-Networking 6100') }
    @{ Label = 'Host application'; Field = 'HostApplication'; RecordKinds = @(
        'PowerShell 4103', 'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'PowerShell host ID'; Field = 'HostId'; RecordKinds = @(
        'PowerShell 4103', 'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'PowerShell host'; Field = 'HostName'; RecordKinds = @(
        'PowerShell 4103', 'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'PowerShell host version'; Field = 'HostVersion'; RecordKinds = @(
        'PowerShell 4103', 'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'New process path'; Field = 'Image'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Process'; Field = 'Image'; RecordKinds = @('Sysmon 3', 'Sysmon 9') }
    @{ Label = 'Process path'; Field = 'Image'; RecordKinds = @(
        'Sysmon 2', 'Sysmon 5', 'Sysmon 7', 'Sysmon 11', 'Sysmon 13', 'Sysmon 14', 'Sysmon 15', 'Sysmon 17', 'Sysmon 18', 'Sysmon 22', 'Sysmon 23'
        'Sysmon 26'
    ) }
    @{ Label = 'Driver path'; Field = 'ImageLoaded'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'Module path'; Field = 'ImageLoaded'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Service binary path'; Field = 'ImagePath'; RecordKinds = @('System 7045') }
    @{ Label = 'Initiated by process'; Field = 'Initiated'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Device instance ID'; Field = 'InstallDeviceID/DeviceInstanceID'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Driver description'; Field = 'InstallDeviceID/DriverDescription'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Driver name'; Field = 'InstallDeviceID/DriverName'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Driver provider'; Field = 'InstallDeviceID/DriverProvider'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Driver version'; Field = 'InstallDeviceID/DriverVersion'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Install status'; Field = 'InstallDeviceID/InstallStatus'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Setup class'; Field = 'InstallDeviceID/SetupClass'; RecordKinds = @('UserPnp 20001') }
    @{ Label = 'Runspace pool instance ID'; Field = 'InstanceId'; RecordKinds = @('PowerShell 8194') }
    @{ Label = 'Task instance ID'; Field = 'InstanceId'; RecordKinds = @('TaskScheduler 100', 'TaskScheduler 102', 'TaskScheduler 103', 'TaskScheduler 111', 'TaskScheduler 119') }
    @{ Label = 'Error report ID'; Field = 'IntegratorReportId'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Integrity level'; Field = 'IntegrityLevel'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Network adapter'; Field = 'InterfaceDescription'; RecordKinds = @(
        'WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003'
    ) }
    @{ Label = 'Interface GUID'; Field = 'InterfaceGuid'; RecordKinds = @('WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003') }
    @{ Label = 'Address in the record'; Field = 'IpAddress'; RecordKinds = @('Security 4648') }
    @{ Label = 'Source address'; Field = 'IpAddress'; RecordKinds = @(
        'Security 4624', 'Security 4625', 'Security 4768', 'Security 4769', 'Security 4770', 'Security 4771', 'Security 5140', 'Security 5145'
    ) }
    @{ Label = 'Port in the record'; Field = 'IpPort'; RecordKinds = @('Security 4648') }
    @{ Label = 'Source port'; Field = 'IpPort'; RecordKinds = @(
        'Security 4624', 'Security 4625', 'Security 4768', 'Security 4769', 'Security 4770', 'Security 4771', 'Security 5140', 'Security 5145'
    ) }
    @{ Label = 'Language code'; Field = 'Language'; RecordKinds = @('MsiInstaller 1033') }
    @{ Label = 'Launch asked for'; Field = 'LastAccessedTime'; RecordKinds = @('RecentApps entry') }
    @{ Label = 'Launch asked for'; Field = 'LastRunTime'; RecordKinds = @('UserAssist value', 'UserAssist shortcut') }
    @{ Label = 'Launch count in RecentApps'; Field = 'LaunchCount'; RecordKinds = @('RecentApps entry') }
    @{ Label = 'Launch count in UserAssist'; Field = 'LaunchCount'; RecordKinds = @('UserAssist value') }
    @{ Label = 'Launch count of the shortcut'; Field = 'LaunchCount'; RecordKinds = @('UserAssist shortcut') }
    @{ Label = 'Launched'; Field = 'Launched'; RecordKinds = @('UserAssist value', 'RecentApps entry') }
    @{ Label = 'Adapter MAC address'; Field = 'LocalMac'; RecordKinds = @('WLAN-AutoConfig 11000') }
    @{ Label = 'Device location'; Field = 'LocationInformation'; RecordKinds = @('Security 6416', 'Security 6422', 'Security 6423') }
    @{ Label = 'Backup path'; Field = 'LogFileCleared/BackupPath'; RecordKinds = @('System 104') }
    @{ Label = 'Cleared log'; Field = 'LogFileCleared/Channel'; RecordKinds = @('System 104') }
    @{ Label = 'Acting account domain'; Field = 'LogFileCleared/SubjectDomainName'; RecordKinds = @('Security 1102', 'System 104') }
    @{ Label = 'Acting logon ID'; Field = 'LogFileCleared/SubjectLogonId'; RecordKinds = @('Security 1102') }
    @{ Label = 'Acting account'; Field = 'LogFileCleared/SubjectUserName'; RecordKinds = @('Security 1102', 'System 104') }
    @{ Label = 'Acting account SID'; Field = 'LogFileCleared/SubjectUserSid'; RecordKinds = @('Security 1102') }
    @{ Label = 'Runs as logon ID'; Field = 'LogonId'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Session logon ID'; Field = 'LogonID'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Logon process'; Field = 'LogonProcessName'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4649') }
    @{ Label = 'Logon type'; Field = 'LogonType'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4634') }
    @{ Label = 'Major version'; Field = 'MajorVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Integrity level SID'; Field = 'MandatoryLabel'; RecordKinds = @('Security 4688') }
    @{ Label = 'Manufacturer'; Field = 'Manufacturer'; RecordKinds = @('MsiInstaller 1033') }
    @{ Label = 'Master key ID'; Field = 'MasterKeyId'; RecordKinds = @('Security 4692', 'Security 4693', 'Security 4694', 'Security 4695') }
    @{ Label = 'Max runspaces given'; Field = 'MaxRunspaces'; RecordKinds = @('PowerShell 8194') }
    @{ Label = 'Added member'; Field = 'MemberName'; RecordKinds = @(
        'Security 4728', 'Security 4732', 'Security 4746', 'Security 4751', 'Security 4756', 'Security 4761'
    ) }
    @{ Label = 'Removed member'; Field = 'MemberName'; RecordKinds = @(
        'Security 4729', 'Security 4733', 'Security 4747', 'Security 4752', 'Security 4757', 'Security 4762'
    ) }
    @{ Label = 'Membership expiration time'; Field = 'MembershipExpirationTime'; RecordKinds = @(
        'Security 4728', 'Security 4732', 'Security 4746', 'Security 4751', 'Security 4756', 'Security 4761'
    ) }
    @{ Label = 'Added member SID'; Field = 'MemberSid'; RecordKinds = @(
        'Security 4728', 'Security 4732', 'Security 4746', 'Security 4751', 'Security 4756', 'Security 4761'
    ) }
    @{ Label = 'Removed member SID'; Field = 'MemberSid'; RecordKinds = @(
        'Security 4729', 'Security 4733', 'Security 4747', 'Security 4752', 'Security 4757', 'Security 4762'
    ) }
    @{ Label = 'Installer message'; Field = 'Message'; RecordKinds = @('MsiInstaller 11707') }
    @{ Label = 'Script block part number'; Field = 'MessageNumber'; RecordKinds = @('PowerShell 4104') }
    @{ Label = 'Script block part count'; Field = 'MessageTotal'; RecordKinds = @('PowerShell 4104') }
    @{ Label = 'Minor version'; Field = 'MinorVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Min runspaces given'; Field = 'MinRunspaces'; RecordKinds = @('PowerShell 8194') }
    @{ Label = 'Module name'; Field = 'ModuleName'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Module path'; Field = 'ModulePath'; RecordKinds = @('Application Error 1000') }
    @{ Label = 'Removed naming context'; Field = 'NamingContext'; RecordKinds = @('Security 4929') }
    @{ Label = 'New configuration value'; Field = 'New Value'; RecordKinds = @('Defender 5007') }
    @{ Label = 'New time zone bias'; Field = 'NewBias'; RecordKinds = @('Kernel-General 22') }
    @{ Label = 'New date'; Field = 'NewDate'; RecordKinds = @('Security 4616') }
    @{ Label = 'New engine state'; Field = 'NewEngineState'; RecordKinds = @('Windows PowerShell 400', 'Windows PowerShell 403') }
    @{ Label = 'New user limit'; Field = 'NewMaxUsers'; RecordKinds = @('Security 5143') }
    @{ Label = 'New registry path'; Field = 'NewName'; RecordKinds = @('Sysmon 14') }
    @{ Label = 'New object DN'; Field = 'NewObjectDN'; RecordKinds = @('Security 5138', 'Security 5139') }
    @{ Label = 'New process path'; Field = 'NewProcessName'; RecordKinds = @('Security 4688') }
    @{ Label = 'New provider state'; Field = 'NewProviderState'; RecordKinds = @('Windows PowerShell 600') }
    @{ Label = 'New share comment'; Field = 'NewRemark'; RecordKinds = @('Security 5143') }
    @{ Label = 'New security descriptor'; Field = 'NewSd'; RecordKinds = @('Security 4670') }
    @{ Label = 'New security descriptor'; Field = 'NewSD'; RecordKinds = @('Security 5143') }
    @{ Label = 'New offline caching flags'; Field = 'NewShareFlags'; RecordKinds = @('Security 5143') }
    @{ Label = 'New account name'; Field = 'NewTargetUserName'; RecordKinds = @('Security 4781') }
    @{ Label = 'Clock after the change'; Field = 'NewTime'; RecordKinds = @('Kernel-General 1', 'Security 4616') }
    @{ Label = 'New UserAccountControl flags'; Field = 'NewUacValue'; RecordKinds = @('Security 4741', 'Security 4742') }
    @{ Label = 'New value data'; Field = 'NewValue'; RecordKinds = @('Security 4657') }
    @{ Label = 'New value type'; Field = 'NewValueType'; RecordKinds = @('Security 4657') }
    @{ Label = 'Hidden network'; Field = 'NonBroadcast'; RecordKinds = @('WLAN-AutoConfig 8001') }
    @{ Label = 'Object class'; Field = 'ObjectClass'; RecordKinds = @(
        'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5141'
    ) }
    @{ Label = 'Object DN'; Field = 'ObjectDN'; RecordKinds = @('Security 5136', 'Security 5137', 'Security 5141') }
    @{ Label = 'Directory object'; Field = 'ObjectName'; RecordKinds = @('Security 4662') }
    @{ Label = 'Object name'; Field = 'ObjectName'; RecordKinds = @('Security 4656', 'Security 4663', 'Security 4670', 'Security 4674') }
    @{ Label = 'Registry key'; Field = 'ObjectName'; RecordKinds = @('Security 4657') }
    @{ Label = 'Calling subsystem'; Field = 'ObjectServer'; RecordKinds = @('Security 4673', 'Security 4674') }
    @{ Label = 'Object type'; Field = 'ObjectType'; RecordKinds = @(
        'Security 4656', 'Security 4662', 'Security 4663', 'Security 4670', 'Security 4674'
    ) }
    @{ Label = 'Registry value name'; Field = 'ObjectValueName'; RecordKinds = @('Security 4657') }
    @{ Label = 'Old configuration value'; Field = 'Old Value'; RecordKinds = @('Defender 5007') }
    @{ Label = 'Old time zone bias'; Field = 'OldBias'; RecordKinds = @('Kernel-General 22') }
    @{ Label = 'Old user limit'; Field = 'OldMaxUsers'; RecordKinds = @('Security 5143') }
    @{ Label = 'Old object DN'; Field = 'OldObjectDN'; RecordKinds = @('Security 5138', 'Security 5139') }
    @{ Label = 'Old share comment'; Field = 'OldRemark'; RecordKinds = @('Security 5143') }
    @{ Label = 'Old security descriptor'; Field = 'OldSd'; RecordKinds = @('Security 4670') }
    @{ Label = 'Old security descriptor'; Field = 'OldSD'; RecordKinds = @('Security 5143') }
    @{ Label = 'Old offline caching flags'; Field = 'OldShareFlags'; RecordKinds = @('Security 5143') }
    @{ Label = 'Old account name'; Field = 'OldTargetUserName'; RecordKinds = @('Security 4781') }
    @{ Label = 'Clock before the change'; Field = 'OldTime'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Old value data'; Field = 'OldValue'; RecordKinds = @('Security 4657') }
    @{ Label = 'Old value type'; Field = 'OldValueType'; RecordKinds = @('Security 4657') }
    @{ Label = '802.1X enabled'; Field = 'OnexEnabled'; RecordKinds = @('WLAN-AutoConfig 8001', 'WLAN-AutoConfig 11000') }
    @{ Label = 'WMI event consumer'; Field = 'Operation_ESStoConsumerBinding/CONSUMER'; RecordKinds = @('WMI-Activity 5861') }
    @{ Label = 'WMI event filter'; Field = 'Operation_ESStoConsumerBinding/ESS'; RecordKinds = @('WMI-Activity 5861') }
    @{ Label = 'WMI namespace'; Field = 'Operation_ESStoConsumerBinding/Namespace'; RecordKinds = @('WMI-Activity 5861') }
    @{ Label = 'Filter and consumer definitions'; Field = 'Operation_ESStoConsumerBinding/PossibleCause'; RecordKinds = @('WMI-Activity 5861') }
    @{ Label = 'Provider start result code'; Field = 'Operation_StartedOperational/Code'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'Provider host process'; Field = 'Operation_StartedOperational/HostProcess'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'Provider host process ID'; Field = 'Operation_StartedOperational/ProcessID'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'WMI provider'; Field = 'Operation_StartedOperational/ProviderName'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'WMI provider path'; Field = 'Operation_StartedOperational/ProviderPath'; RecordKinds = @('WMI-Activity 5857') }
    @{ Label = 'Client machine given'; Field = 'Operation_TemporaryEssStarted/ClientMachine'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'WMI namespace'; Field = 'Operation_TemporaryEssStarted/NamespaceName'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'Registration type'; Field = 'Operation_TemporaryEssStarted/PossibleCause'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'Client process ID given'; Field = 'Operation_TemporaryEssStarted/Processid'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'WMI event query'; Field = 'Operation_TemporaryEssStarted/Query'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'User given'; Field = 'Operation_TemporaryEssStarted/User'; RecordKinds = @('WMI-Activity 5860') }
    @{ Label = 'WinRM operation'; Field = 'operationName'; RecordKinds = @('WinRM 142') }
    @{ Label = 'Operation type'; Field = 'OperationType'; RecordKinds = @('Security 4657', 'Security 4662', 'Security 5136') }
    @{ Label = 'Authentication package'; Field = 'PackageName'; RecordKinds = @('Security 4776') }
    @{ Label = 'Bug check'; Field = 'param1'; RecordKinds = @('WER-SystemErrorReporting 1001') }
    @{ Label = 'Initiating process'; Field = 'param1'; RecordKinds = @('User32 1074') }
    @{ Label = 'Listener process ID'; Field = 'param1'; RecordKinds = @('PowerShell 53504') }
    @{ Label = 'New runspace state'; Field = 'param1'; RecordKinds = @('PowerShell 8197') }
    @{ Label = 'Runspace instance ID'; Field = 'param1'; RecordKinds = @('PowerShell 8193') }
    @{ Label = 'Service'; Field = 'param1'; RecordKinds = @('System 7034', 'System 7036', 'System 7040') }
    @{ Label = 'Time-out (ms)'; Field = 'param1'; RecordKinds = @('System 7009') }
    @{ Label = 'Destination host'; Field = 'param1'; RecordKinds = @('DistributedCOM 10028') }
    @{ Label = 'Listener AppDomain'; Field = 'param2'; RecordKinds = @('PowerShell 53504') }
    @{ Label = 'Memory dump file'; Field = 'param2'; RecordKinds = @('WER-SystemErrorReporting 1001') }
    @{ Label = 'New service state'; Field = 'param2'; RecordKinds = @('System 7036') }
    @{ Label = 'Old start type'; Field = 'param2'; RecordKinds = @('System 7040') }
    @{ Label = 'Service'; Field = 'param2'; RecordKinds = @('System 7009') }
    @{ Label = 'Shutdown host'; Field = 'param2'; RecordKinds = @('User32 1074') }
    @{ Label = 'Unexpected termination count'; Field = 'param2'; RecordKinds = @('System 7034') }
    @{ Label = 'Process ID (hexadecimal)'; Field = 'param2'; RecordKinds = @('DistributedCOM 10028') }
    @{ Label = 'Crash report ID'; Field = 'param3'; RecordKinds = @('WER-SystemErrorReporting 1001') }
    @{ Label = 'New start type'; Field = 'param3'; RecordKinds = @('System 7040') }
    @{ Label = 'Shutdown reason'; Field = 'param3'; RecordKinds = @('User32 1074') }
    @{ Label = 'Process path'; Field = 'param3'; RecordKinds = @('DistributedCOM 10028') }
    @{ Label = 'Shutdown reason code'; Field = 'param4'; RecordKinds = @('User32 1074') }
    @{ Label = 'COM class'; Field = 'param4'; RecordKinds = @('DistributedCOM 10028') }
    @{ Label = 'Shutdown type'; Field = 'param5'; RecordKinds = @('User32 1074') }
    @{ Label = 'Shutdown comment'; Field = 'param6'; RecordKinds = @('User32 1074') }
    @{ Label = 'Acting account'; Field = 'param7'; RecordKinds = @('User32 1074') }
    @{ Label = 'Parent command line'; Field = 'ParentCommandLine'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Parent process path'; Field = 'ParentImage'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'Parent process path'; Field = 'ParentProcessName'; RecordKinds = @('Security 4688') }
    @{ Label = 'Password last set'; Field = 'PasswordLastSet'; RecordKinds = @('Security 4720', 'Security 4738', 'Security 4741', 'Security 4742') }
    @{ Label = 'Path given'; Field = 'Path'; RecordKinds = @('PowerShell 4104') }
    @{ Label = 'Threat location'; Field = 'Path'; RecordKinds = @(
        'Defender 1008', 'Defender 1010', 'Defender 1116', 'Defender 1117', 'Defender 1118', 'Defender 1119'
    ) }
    @{ Label = 'Threat location'; Field = 'Path Found'; RecordKinds = @('Defender 1006', 'Defender 1008', 'Defender 1015') }
    @{ Label = 'Command invocations'; Field = 'Payload'; RecordKinds = @('PowerShell 4103') }
    @{ Label = 'Error'; Field = 'Payload'; RecordKinds = @('PowerShell 4100') }
    @{ Label = 'Radio type'; Field = 'PHYType'; RecordKinds = @('WLAN-AutoConfig 8001') }
    @{ Label = 'Pipeline ID'; Field = 'PipelineId'; RecordKinds = @(
        'PowerShell 4103', 'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'Pipe name'; Field = 'PipeName'; RecordKinds = @('Sysmon 17', 'Sysmon 18') }
    @{ Label = 'Power button timestamp'; Field = 'PowerButtonTimestamp'; RecordKinds = @('Kernel-Power 41') }
    @{ Label = 'Pre-authentication type'; Field = 'PreAuthType'; RecordKinds = @('Security 4771') }
    @{ Label = 'Old engine version'; Field = 'Previous Engine Version'; RecordKinds = @('Defender 2003') }
    @{ Label = 'Old creation time'; Field = 'PreviousCreationUtcTime'; RecordKinds = @('Sysmon 2') }
    @{ Label = 'Old date'; Field = 'PreviousDate'; RecordKinds = @('Security 4616') }
    @{ Label = 'Previous engine state'; Field = 'PreviousEngineState'; RecordKinds = @('Windows PowerShell 400', 'Windows PowerShell 403') }
    @{ Label = 'Clock before the change'; Field = 'PreviousTime'; RecordKinds = @('Security 4616') }
    @{ Label = 'Primary group RID'; Field = 'PrimaryGroupId'; RecordKinds = @('Security 4720', 'Security 4741') }
    @{ Label = 'Privileges requested'; Field = 'PrivilegeList'; RecordKinds = @('Security 4673', 'Security 4674') }
    @{ Label = 'Privileges used'; Field = 'PrivilegeList'; RecordKinds = @('Security 4656') }
    @{ Label = 'Sensitive privileges assigned'; Field = 'PrivilegeList'; RecordKinds = @('Security 4672') }
    @{ Label = 'Process given'; Field = 'Process Name'; RecordKinds = @(
        'Defender 1006', 'Defender 1015', 'Defender 1116', 'Defender 1117', 'Defender 1118', 'Defender 1119'
    ) }
    @{ Label = 'Process ID'; Field = 'ProcessID'; RecordKinds = @('Kernel-General 1', 'Security 5156', 'Security 5157') }
    @{ Label = 'Process ID'; Field = 'ProcessId'; RecordKinds = @(
        'Security 4616', 'Security 4649', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4663', 'Security 4670'
        'Security 5152', 'Security 5154', 'Security 5155', 'Security 5156', 'Security 5158', 'Security 5159'
    ) }
    @{ Label = 'Process ID (hexadecimal)'; Field = 'ProcessId'; RecordKinds = @('Application Error 1000', 'Application Hang 1002') }
    @{ Label = 'Process name'; Field = 'ProcessName'; RecordKinds = @('Security 4649') }
    @{ Label = 'Process path'; Field = 'ProcessName'; RecordKinds = @(
        'Kernel-General 1', 'Security 4616', 'Security 4624', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660'
        'Security 4663', 'Security 4670', 'Security 4673', 'Security 4674', 'Security 4689'
    ) }
    @{ Label = 'Product'; Field = 'Product'; RecordKinds = @('MsiInstaller 1022', 'MsiInstaller 1033', 'MsiInstaller 11707') }
    @{ Label = 'Product name'; Field = 'Product Name'; RecordKinds = @('Defender 5001', 'Defender 5010', 'Defender 5012') }
    @{ Label = 'Product version'; Field = 'Product Version'; RecordKinds = @(
        'Defender 5001', 'Defender 5007', 'Defender 5010', 'Defender 5012', 'Defender 5013'
    ) }
    @{ Label = 'Wireless profile name'; Field = 'ProfileName'; RecordKinds = @(
        'WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003'
    ) }
    @{ Label = 'Network profile'; Field = 'Profiles'; RecordKinds = @('Security 5031') }
    @{ Label = 'Program'; Field = 'Program'; RecordKinds = @('UserAssist value', 'RecentApps entry') }
    @{ Label = 'Program'; Field = 'AppPath'; RecordKinds = @('RecentApps entry') }
    @{ Label = 'Programmed wake time AC'; Field = 'ProgrammedWakeTimeAc'; RecordKinds = @('Kernel-Power 107', '') }
    @{ Label = 'Programmed wake time DC'; Field = 'ProgrammedWakeTimeDc'; RecordKinds = @('Kernel-Power 107', '') }
    @{ Label = 'Properties'; Field = 'Properties'; RecordKinds = @('Security 4662') }
    @{ Label = 'Protected data flags'; Field = 'ProtectedDataFlags'; RecordKinds = @('Security 4694', 'Security 4695') }
    @{ Label = 'Protocol'; Field = 'Protocol'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Protocol number'; Field = 'Protocol'; RecordKinds = @(
        'Security 5152', 'Security 5154', 'Security 5155', 'Security 5156', 'Security 5157', 'Security 5158', 'Security 5159'
    ) }
    @{ Label = 'PowerShell provider'; Field = 'ProviderName'; RecordKinds = @('Windows PowerShell 600') }
    @{ Label = 'Users with per-user policy'; Field = 'PuaCount'; RecordKinds = @('Security 4902') }
    @{ Label = 'Per-user audit policy ID'; Field = 'PuaPolicyId'; RecordKinds = @('Security 4902') }
    @{ Label = 'QFE version'; Field = 'QfeVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'DNS query name'; Field = 'QueryName'; RecordKinds = @('Sysmon 22') }
    @{ Label = 'DNS query results'; Field = 'QueryResults'; RecordKinds = @('Sysmon 22') }
    @{ Label = 'DNS query status'; Field = 'QueryStatus'; RecordKinds = @('Sysmon 22') }
    @{ Label = 'Hardware clock in UTC'; Field = 'RealTimeIsUniversal'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Change reason code'; Field = 'Reason'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Disconnect reason'; Field = 'Reason'; RecordKinds = @('WLAN-AutoConfig 8003') }
    @{ Label = 'Reason given'; Field = 'Reason'; RecordKinds = @('Defender 3002') }
    @{ Label = 'Sleep reason'; Field = 'Reason'; RecordKinds = @('Kernel-Power 42') }
    @{ Label = 'Failure reason'; Field = 'Reason'; RecordKinds = @('SMBClient 30803', 'SMBClient 31010') }
    @{ Label = 'Failure reason code'; Field = 'ReasonCode'; RecordKinds = @('WLAN-AutoConfig 8002') }
    @{ Label = 'Recovery key ID'; Field = 'RecoveryKeyId'; RecordKinds = @('Security 4692', 'Security 4693') }
    @{ Label = 'Recovery reason given'; Field = 'RecoveryReason'; RecordKinds = @('Security 4693') }
    @{ Label = 'Key backup server'; Field = 'RecoveryServer'; RecordKinds = @('Security 4692') }
    @{ Label = 'Recovery server given'; Field = 'RecoveryServer'; RecordKinds = @('Security 4693') }
    @{ Label = 'Path within share'; Field = 'RelativeTargetName'; RecordKinds = @('Security 5145') }
    @{ Label = 'Destination address'; Field = 'RemoteAddress'; RecordKinds = @('SMBClient 30803') }
    @{ Label = 'User given for remediation'; Field = 'Remediation User'; RecordKinds = @('Defender 1117') }
    @{ Label = 'Error report ID'; Field = 'ReportId'; RecordKinds = @('Application Hang 1002') }
    @{ Label = 'Request ticket hash'; Field = 'RequestTicketHash'; RecordKinds = @('Security 4770') }
    @{ Label = 'Request type'; Field = 'RequestType'; RecordKinds = @('Security 4649') }
    @{ Label = 'Resource attributes'; Field = 'ResourceAttributes'; RecordKinds = @('Security 4663') }
    @{ Label = 'Resource URI'; Field = 'resourceUri'; RecordKinds = @('WinRM 91') }
    @{ Label = 'Response ticket hash'; Field = 'ResponseTicketHash'; RecordKinds = @('Security 4770') }
    @{ Label = 'Action return code'; Field = 'ResultCode'; RecordKinds = @('TaskScheduler 201') }
    @{ Label = 'Error'; Field = 'ResultCode'; RecordKinds = @('TaskScheduler 101', 'TaskScheduler 103', 'TaskScheduler 202', 'TaskScheduler 203') }
    @{ Label = 'Signal strength'; Field = 'RSSI'; RecordKinds = @('WLAN-AutoConfig 8002') }
    @{ Label = 'Runspace ID'; Field = 'RunspaceId'; RecordKinds = @(
        'PowerShell 4103', 'PowerShell 4105', 'PowerShell 4106', 'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'Run count in the Prefetch file'; Field = 'RunCount'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Run time'; Field = 'RunTime'; RecordKinds = @('Prefetch run') }
    @{ Label = 'Group SAM name'; Field = 'SamAccountName'; RecordKinds = @(
        'Security 4727', 'Security 4731', 'Security 4744', 'Security 4749', 'Security 4754', 'Security 4759'
    ) }
    @{ Label = 'New group SAM name'; Field = 'SamAccountName'; RecordKinds = @(
        'Security 4735', 'Security 4737', 'Security 4745', 'Security 4750', 'Security 4755', 'Security 4760'
    ) }
    @{ Label = 'SAM account name'; Field = 'SamAccountName'; RecordKinds = @('Security 4720', 'Security 4738', 'Security 4741', 'Security 4742') }
    @{ Label = 'Scan ID'; Field = 'Scan ID'; RecordKinds = @('Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005') }
    @{ Label = 'Scan scope'; Field = 'Scan Parameters'; RecordKinds = @('Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005') }
    @{ Label = 'Scanned resources'; Field = 'Scan Resources'; RecordKinds = @('Defender 1000') }
    @{ Label = 'Scan duration hours'; Field = 'Scan Time Hours'; RecordKinds = @('Defender 1001') }
    @{ Label = 'Scan duration minutes'; Field = 'Scan Time Minutes'; RecordKinds = @('Defender 1001') }
    @{ Label = 'Scan duration seconds'; Field = 'Scan Time Seconds'; RecordKinds = @('Defender 1001') }
    @{ Label = 'Scan type'; Field = 'Scan Type'; RecordKinds = @('Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005') }
    @{ Label = 'Configuration schema version'; Field = 'SchemaVersion'; RecordKinds = @('Sysmon 4') }
    @{ Label = 'Script block ID'; Field = 'ScriptBlockId'; RecordKinds = @('PowerShell 4104', 'PowerShell 4105', 'PowerShell 4106') }
    @{ Label = 'Script block text'; Field = 'ScriptBlockText'; RecordKinds = @('PowerShell 4104') }
    @{ Label = 'Script'; Field = 'ScriptName'; RecordKinds = @('PowerShell 4103', 'Windows PowerShell 800') }
    @{ Label = 'Security intelligence attempted'; Field = 'Security intelligence Attempted'; RecordKinds = @('Defender 2004') }
    @{ Label = 'Sequence number'; Field = 'SequenceNumber'; RecordKinds = @(
        'PowerShell 4103', 'Windows PowerShell 400', 'Windows PowerShell 403', 'Windows PowerShell 600', 'Windows PowerShell 800'
    ) }
    @{ Label = 'Server name'; Field = 'ServerName'; RecordKinds = @('SMBClient 30803', 'SMBClient 31001') }
    @{ Label = 'Privileged service'; Field = 'Service'; RecordKinds = @('Security 4673') }
    @{ Label = 'Runs as'; Field = 'ServiceAccount'; RecordKinds = @('Security 4697') }
    @{ Label = 'Service binary path'; Field = 'ServiceFileName'; RecordKinds = @('Security 4697') }
    @{ Label = 'Kerberos service'; Field = 'ServiceName'; RecordKinds = @('Security 4771') }
    @{ Label = 'Kerberos service account'; Field = 'ServiceName'; RecordKinds = @('Security 4769', 'Security 4770') }
    @{ Label = 'Service display name'; Field = 'ServiceName'; RecordKinds = @('System 7045') }
    @{ Label = 'Service name'; Field = 'ServiceName'; RecordKinds = @('Security 4697') }
    @{ Label = 'Service principal names'; Field = 'ServicePrincipalNames'; RecordKinds = @('Security 4741') }
    @{ Label = 'Kerberos service account SID'; Field = 'ServiceSid'; RecordKinds = @('Security 4768', 'Security 4769', 'Security 4770') }
    @{ Label = 'Service start type'; Field = 'ServiceStartType'; RecordKinds = @('Security 4697') }
    @{ Label = 'Service type'; Field = 'ServiceType'; RecordKinds = @('Security 4697', 'System 7045') }
    @{ Label = 'Service version'; Field = 'ServiceVersion'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Destination session ID'; Field = 'SessionId'; RecordKinds = @('RDPClient 1027') }
    @{ Label = 'Session ID'; Field = 'SessionId'; RecordKinds = @('Security 4800', 'Security 4801', 'Security 4802', 'Security 4803') }
    @{ Label = 'Session name'; Field = 'SessionName'; RecordKinds = @('Security 4778', 'Security 4779') }
    @{ Label = 'Threat severity'; Field = 'Severity Name'; RecordKinds = @(
        'Defender 1006', 'Defender 1007', 'Defender 1010', 'Defender 1015', 'Defender 1116', 'Defender 1117'
    ) }
    @{ Label = 'Share local path'; Field = 'ShareLocalPath'; RecordKinds = @(
        'Security 5140', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145'
    ) }
    @{ Label = 'Share name'; Field = 'ShareName'; RecordKinds = @(
        'Security 5140', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145', 'SMBClient 31010'
    ) }
    @{ Label = 'WinRM shell ID'; Field = 'shellId'; RecordKinds = @('WinRM 91') }
    @{ Label = 'Launch asked for by'; Field = 'SID'; RecordKinds = @('UserAssist value', 'RecentApps entry', 'UserAssist shortcut') }
    @{ Label = 'Shortcut'; Field = 'Shortcut'; RecordKinds = @('UserAssist shortcut') }
    @{ Label = 'Runs as SID'; Field = 'SID'; RecordKinds = @('BAM value') }
    @{ Label = 'Runs as SID'; Field = 'Sid'; RecordKinds = @('SRUM application timeline row') }
    @{ Label = 'Runs as SID'; Field = 'Sid'; RecordKinds = @('SRUM use in a period', 'SRUM use by file name') }
    @{ Label = 'Program or app'; Field = 'ExeInfo'; RecordKinds = @('SRUM use in a period') }
    @{ Label = 'Program (file name only)'; Field = 'ExeInfo'; RecordKinds = @('SRUM use by file name') }
    @{ Label = 'Used after'; Field = 'InUseAfter'; RecordKinds = @('SRUM use in a period', 'SRUM use by file name') }
    @{ Label = 'Use last recorded'; Field = 'LastRecorded'; RecordKinds = @('SRUM use in a period', 'SRUM use by file name') }
    @{ Label = 'Times recorded'; Field = 'TimesRecorded'; RecordKinds = @('SRUM use in a period', 'SRUM use by file name') }
    @{ Label = 'Bytes sent'; Field = 'BytesSent'; RecordKinds = @('SRUM use in a period') }
    @{ Label = 'Bytes received'; Field = 'BytesReceived'; RecordKinds = @('SRUM use in a period') }
    @{ Label = 'Command'; Field = 'Command'; RecordKinds = @('RunMRU key') }
    @{ Label = 'Opened at or before this time'; Field = 'OtherCommands'; RecordKinds = @('RunMRU key') }
    @{ Label = 'Opened at or before this time, order not known'; Field = 'CommandsNotOrdered'; RecordKinds = @('RunMRU key') }
    @{ Label = 'Opened by'; Field = 'SID'; RecordKinds = @('RunMRU key') }
    @{ Label = 'File SHA-1'; Field = 'SHA1'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'Original file name'; Field = 'OriginalFileName'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'File path'; Field = 'FullPath'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'SHA-1 of its first 31,457,280 bytes'; Field = 'SHA1OfFirstBytes'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'File size in bytes'; Field = 'Size'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'Product'; Field = 'ProductName'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'Publisher'; Field = 'Publisher'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'File version'; Field = 'Version'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'Folder'; Field = 'Folder'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'Files'; Field = 'Files'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'File paths'; Field = 'FilePaths'; RecordKinds = @('Amcache file entry') }
    @{ Label = 'File last modified'; Field = 'LastModifiedTimeUTC'; RecordKinds = @('ShimCache entry') }
    @{ Label = 'Friendly name'; Field = 'FriendlyAppName'; RecordKinds = @('MUICache value') }
    @{ Label = 'Company'; Field = 'ApplicationCompany'; RecordKinds = @('MUICache value') }
    @{ Label = 'Group SID history'; Field = 'SidHistory'; RecordKinds = @(
        'Security 4735', 'Security 4737', 'Security 4745', 'Security 4750', 'Security 4755', 'Security 4760'
    ) }
    @{ Label = 'SID history'; Field = 'SidHistory'; RecordKinds = @('Security 4720', 'Security 4738', 'Security 4741', 'Security 4742') }
    @{ Label = 'Driver signer'; Field = 'Signature'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'Module signer'; Field = 'Signature'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Security intelligence attempted'; Field = 'Signatures Attempted'; RecordKinds = @('Defender 2004') }
    @{ Label = 'Driver signature status'; Field = 'SignatureStatus'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'Module signature status'; Field = 'SignatureStatus'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Driver signed'; Field = 'Signed'; RecordKinds = @('Sysmon 6') }
    @{ Label = 'Module signed'; Field = 'Signed'; RecordKinds = @('Sysmon 7') }
    @{ Label = 'Sleep duration'; Field = 'SleepDuration'; RecordKinds = @('Power-Troubleshooter 1') }
    @{ Label = 'Sleep start time'; Field = 'SleepTime'; RecordKinds = @('Power-Troubleshooter 1', '') }
    @{ Label = 'Update server or share'; Field = 'Source Path'; RecordKinds = @('Defender 2001') }
    @{ Label = 'Requesting server DNS record'; Field = 'SourceAddr'; RecordKinds = @('Security 4929') }
    @{ Label = 'Local address'; Field = 'SourceAddress'; RecordKinds = @('Security 5154', 'Security 5155', 'Security 5158', 'Security 5159') }
    @{ Label = 'Source address'; Field = 'SourceAddress'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157') }
    @{ Label = 'Source replication agent'; Field = 'SourceDRA'; RecordKinds = @('Security 4929') }
    @{ Label = 'Source host'; Field = 'SourceHostname'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Source process path'; Field = 'SourceImage'; RecordKinds = @('Sysmon 8', 'Sysmon 10') }
    @{ Label = 'Source address'; Field = 'SourceIp'; RecordKinds = @('Sysmon 3') }
    @{ Label = 'Local port'; Field = 'SourcePort'; RecordKinds = @('Security 5154', 'Security 5155', 'Security 5158', 'Security 5159') }
    @{ Label = 'Source port'; Field = 'SourcePort'; RecordKinds = @('Security 5152', 'Security 5156', 'Security 5157', 'Sysmon 3') }
    @{ Label = 'Acting account'; Field = 'SourceUser'; RecordKinds = @('Sysmon 8', 'Sysmon 10') }
    @{ Label = 'SSID'; Field = 'SSID'; RecordKinds = @(
        'WLAN-AutoConfig 8001', 'WLAN-AutoConfig 8002', 'WLAN-AutoConfig 8003', 'WLAN-AutoConfig 11000'
    ) }
    @{ Label = 'Thread start address'; Field = 'StartAddress'; RecordKinds = @('Sysmon 8') }
    @{ Label = 'Thread start function'; Field = 'StartFunction'; RecordKinds = @('Sysmon 8') }
    @{ Label = 'Thread start module'; Field = 'StartModule'; RecordKinds = @('Sysmon 8') }
    @{ Label = 'OS start time'; Field = 'StartTime'; RecordKinds = @('Kernel-General 12') }
    @{ Label = 'Service start type'; Field = 'StartType'; RecordKinds = @('System 7045') }
    @{ Label = 'Sysmon service state'; Field = 'State'; RecordKinds = @('Sysmon 4') }
    @{ Label = 'Exit code'; Field = 'Status'; RecordKinds = @('Security 4689') }
    @{ Label = 'Failure status code'; Field = 'Status'; RecordKinds = @('Security 4625') }
    @{ Label = 'Installation status'; Field = 'Status'; RecordKinds = @('MsiInstaller 1033') }
    @{ Label = 'Status code'; Field = 'Status'; RecordKinds = @('SMBClient 30803', 'SMBClient 31010') }
    @{ Label = 'Result code'; Field = 'Status'; RecordKinds = @('Security 4768', 'Security 4769', 'Security 4771', 'Security 4776') }
    @{ Label = 'Status code'; Field = 'StatusCode'; RecordKinds = @('Security 4929') }
    @{ Label = 'OS shutdown time'; Field = 'StopTime'; RecordKinds = @('Kernel-General 13') }
    @{ Label = 'Audit subcategory GUID'; Field = 'SubcategoryGuid'; RecordKinds = @('Security 4719') }
    @{ Label = 'Audit subcategory'; Field = 'SubcategoryId'; RecordKinds = @('Security 4719') }
    @{ Label = 'Acting account domain'; Field = 'SubjectDomainName'; RecordKinds = @(
        'Security 4616', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4662', 'Security 4663'
        'Security 4670', 'Security 4673', 'Security 4674', 'Security 4692', 'Security 4693', 'Security 4694', 'Security 4695', 'Security 4697'
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'Security 4719', 'Security 4720', 'Security 4722'
        'Security 4723', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730'
        'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734', 'Security 4735', 'Security 4737', 'Security 4738', 'Security 4740'
        'Security 4741', 'Security 4742', 'Security 4743', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748'
        'Security 4749', 'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756'
        'Security 4757', 'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4767'
        'Security 4781', 'Security 4798', 'Security 4799', 'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5140'
        'Security 5141', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145', 'Security 6416', 'Security 6422', 'Security 6423'
    ) }
    @{ Label = 'Logged-on account domain'; Field = 'SubjectDomainName'; RecordKinds = @('Security 4672') }
    @{ Label = 'Requester domain'; Field = 'SubjectDomainName'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as domain'; Field = 'SubjectDomainName'; RecordKinds = @('Security 4689') }
    @{ Label = 'Subject account domain'; Field = 'SubjectDomainName'; RecordKinds = @('Security 4649', 'Security 4688') }
    @{ Label = 'Acting logon ID'; Field = 'SubjectLogonId'; RecordKinds = @(
        'Security 4616', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4662', 'Security 4663'
        'Security 4670', 'Security 4673', 'Security 4674', 'Security 4692', 'Security 4693', 'Security 4694', 'Security 4695', 'Security 4697'
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'Security 4719', 'Security 4720', 'Security 4722'
        'Security 4723', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730'
        'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734', 'Security 4735', 'Security 4737', 'Security 4738', 'Security 4740'
        'Security 4741', 'Security 4742', 'Security 4743', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748'
        'Security 4749', 'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756'
        'Security 4757', 'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4767'
        'Security 4781', 'Security 4798', 'Security 4799', 'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5140'
        'Security 5141', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145', 'Security 6416', 'Security 6422', 'Security 6423'
    ) }
    @{ Label = 'Logon ID'; Field = 'SubjectLogonId'; RecordKinds = @('Security 4672') }
    @{ Label = 'Requester logon ID'; Field = 'SubjectLogonId'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as logon ID'; Field = 'SubjectLogonId'; RecordKinds = @('Security 4689') }
    @{ Label = 'Subject logon ID'; Field = 'SubjectLogonId'; RecordKinds = @('Security 4649', 'Security 4688') }
    @{ Label = 'Acting account'; Field = 'SubjectUserName'; RecordKinds = @(
        'Security 4616', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4662', 'Security 4663'
        'Security 4670', 'Security 4673', 'Security 4674', 'Security 4692', 'Security 4693', 'Security 4694', 'Security 4695', 'Security 4697'
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'Security 4719', 'Security 4720', 'Security 4722'
        'Security 4723', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730'
        'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734', 'Security 4735', 'Security 4737', 'Security 4738', 'Security 4740'
        'Security 4741', 'Security 4742', 'Security 4743', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748'
        'Security 4749', 'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756'
        'Security 4757', 'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4767'
        'Security 4781', 'Security 4798', 'Security 4799', 'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5140'
        'Security 5141', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145', 'Security 6416', 'Security 6422', 'Security 6423'
    ) }
    @{ Label = 'Logged-on account'; Field = 'SubjectUserName'; RecordKinds = @('Security 4672') }
    @{ Label = 'Logon requested by'; Field = 'SubjectUserName'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as'; Field = 'SubjectUserName'; RecordKinds = @('Security 4689') }
    @{ Label = 'Subject account'; Field = 'SubjectUserName'; RecordKinds = @('Security 4649', 'Security 4688') }
    @{ Label = 'Acting account SID'; Field = 'SubjectUserSid'; RecordKinds = @(
        'Security 4616', 'Security 4648', 'Security 4656', 'Security 4657', 'Security 4658', 'Security 4660', 'Security 4662', 'Security 4663'
        'Security 4670', 'Security 4673', 'Security 4674', 'Security 4692', 'Security 4693', 'Security 4694', 'Security 4695', 'Security 4697'
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'Security 4719', 'Security 4720', 'Security 4722'
        'Security 4723', 'Security 4724', 'Security 4725', 'Security 4726', 'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730'
        'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734', 'Security 4735', 'Security 4737', 'Security 4738', 'Security 4740'
        'Security 4741', 'Security 4742', 'Security 4743', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748'
        'Security 4749', 'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756'
        'Security 4757', 'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4767'
        'Security 4781', 'Security 4798', 'Security 4799', 'Security 5136', 'Security 5137', 'Security 5138', 'Security 5139', 'Security 5140'
        'Security 5141', 'Security 5142', 'Security 5143', 'Security 5144', 'Security 5145', 'Security 6416', 'Security 6422', 'Security 6423'
    ) }
    @{ Label = 'Logged-on account SID'; Field = 'SubjectUserSid'; RecordKinds = @('Security 4672') }
    @{ Label = 'Requester SID'; Field = 'SubjectUserSid'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as SID'; Field = 'SubjectUserSid'; RecordKinds = @('Security 4689') }
    @{ Label = 'Subject account SID'; Field = 'SubjectUserSid'; RecordKinds = @('Security 4649', 'Security 4688') }
    @{ Label = 'Failure sub-status code'; Field = 'SubStatus'; RecordKinds = @('Security 4625') }
    @{ Label = 'Acting account domain'; Field = 'TargetDomainName'; RecordKinds = @(
        'Security 4647', 'Security 4769', 'Security 4770', 'Security 4801', 'Security 4802', 'Security 4803'
    ) }
    @{ Label = 'Deleted account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4726', 'Security 4743') }
    @{ Label = 'Disabled account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4725') }
    @{ Label = 'Enabled account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4722') }
    @{ Label = 'Explicit credentials account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4648') }
    @{ Label = 'Group domain'; Field = 'TargetDomainName'; RecordKinds = @(
        'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730', 'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734'
        'Security 4735', 'Security 4737', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748', 'Security 4749'
        'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756', 'Security 4757'
        'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4799'
    ) }
    @{ Label = 'Logged-off account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4634') }
    @{ Label = 'Logged-on account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4624', 'Security 4627', 'Security 4964') }
    @{ Label = 'New account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4720', 'Security 4741') }
    @{ Label = 'Renamed account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4781') }
    @{ Label = 'Runs as domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4688') }
    @{ Label = 'Session account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4800') }
    @{ Label = 'Source host'; Field = 'TargetDomainName'; RecordKinds = @('Security 4740') }
    @{ Label = 'Target account domain'; Field = 'TargetDomainName'; RecordKinds = @(
        'Security 4625', 'Security 4649', 'Security 4723', 'Security 4724', 'Security 4738', 'Security 4742', 'Security 4768'
    ) }
    @{ Label = 'Target domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4798') }
    @{ Label = 'Unlocked account domain'; Field = 'TargetDomainName'; RecordKinds = @('Security 4767') }
    @{ Label = 'File path'; Field = 'TargetFilename'; RecordKinds = @('Sysmon 2', 'Sysmon 11', 'Sysmon 15', 'Sysmon 23', 'Sysmon 26') }
    @{ Label = 'Target file name'; Field = 'TargetFileName'; RecordKinds = @('Defender 1015') }
    @{ Label = 'Target process path'; Field = 'TargetImage'; RecordKinds = @('Sysmon 8', 'Sysmon 10') }
    @{ Label = 'Linked logon ID'; Field = 'TargetLinkedLogonId'; RecordKinds = @('Security 4624') }
    @{ Label = 'Acting logon ID'; Field = 'TargetLogonId'; RecordKinds = @('Security 4801', 'Security 4802', 'Security 4803') }
    @{ Label = 'Logon ID'; Field = 'TargetLogonId'; RecordKinds = @(
        'Security 4624', 'Security 4627', 'Security 4634', 'Security 4647', 'Security 4800', 'Security 4964'
    ) }
    @{ Label = 'Runs as logon ID'; Field = 'TargetLogonId'; RecordKinds = @('Security 4688') }
    @{ Label = 'Old registry path'; Field = 'TargetObject'; RecordKinds = @('Sysmon 14') }
    @{ Label = 'Registry path'; Field = 'TargetObject'; RecordKinds = @('Sysmon 13') }
    @{ Label = 'Outbound connections account domain'; Field = 'TargetOutboundDomainName'; RecordKinds = @('Security 4624') }
    @{ Label = 'Outbound connections account'; Field = 'TargetOutboundUserName'; RecordKinds = @('Security 4624') }
    @{ Label = 'Destination host'; Field = 'TargetServerName'; RecordKinds = @('Security 4648') }
    @{ Label = 'Deleted account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4726', 'Security 4743') }
    @{ Label = 'Disabled account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4725') }
    @{ Label = 'Enabled account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4722') }
    @{ Label = 'Group SID'; Field = 'TargetSid'; RecordKinds = @(
        'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730', 'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734'
        'Security 4735', 'Security 4737', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748', 'Security 4749'
        'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756', 'Security 4757'
        'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4799'
    ) }
    @{ Label = 'Locked account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4740') }
    @{ Label = 'New account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4720', 'Security 4741') }
    @{ Label = 'Renamed account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4781') }
    @{ Label = 'Target account SID'; Field = 'TargetSid'; RecordKinds = @(
        'Security 4723', 'Security 4724', 'Security 4738', 'Security 4742', 'Security 4768', 'Security 4771', 'Security 4798'
    ) }
    @{ Label = 'Unlocked account SID'; Field = 'TargetSid'; RecordKinds = @('Security 4767') }
    @{ Label = 'Power state before the wake'; Field = 'TargetState'; RecordKinds = @('Kernel-Power 107') }
    @{ Label = 'Target account'; Field = 'TargetUser'; RecordKinds = @('Sysmon 8', 'Sysmon 10') }
    @{ Label = 'Acting account'; Field = 'TargetUserName'; RecordKinds = @(
        'Security 4647', 'Security 4769', 'Security 4770', 'Security 4801', 'Security 4802', 'Security 4803'
    ) }
    @{ Label = 'Deleted account'; Field = 'TargetUserName'; RecordKinds = @('Security 4726', 'Security 4743') }
    @{ Label = 'Disabled account'; Field = 'TargetUserName'; RecordKinds = @('Security 4725') }
    @{ Label = 'Enabled account'; Field = 'TargetUserName'; RecordKinds = @('Security 4722') }
    @{ Label = 'Explicit credentials account'; Field = 'TargetUserName'; RecordKinds = @('Security 4648') }
    @{ Label = 'Group'; Field = 'TargetUserName'; RecordKinds = @(
        'Security 4727', 'Security 4728', 'Security 4729', 'Security 4730', 'Security 4731', 'Security 4732', 'Security 4733', 'Security 4734'
        'Security 4735', 'Security 4737', 'Security 4744', 'Security 4745', 'Security 4746', 'Security 4747', 'Security 4748', 'Security 4749'
        'Security 4750', 'Security 4751', 'Security 4752', 'Security 4753', 'Security 4754', 'Security 4755', 'Security 4756', 'Security 4757'
        'Security 4758', 'Security 4759', 'Security 4760', 'Security 4761', 'Security 4762', 'Security 4763', 'Security 4799'
    ) }
    @{ Label = 'Locked account'; Field = 'TargetUserName'; RecordKinds = @('Security 4740') }
    @{ Label = 'Logged-off account'; Field = 'TargetUserName'; RecordKinds = @('Security 4634') }
    @{ Label = 'Logged-on account'; Field = 'TargetUserName'; RecordKinds = @('Security 4624', 'Security 4627', 'Security 4964') }
    @{ Label = 'New account'; Field = 'TargetUserName'; RecordKinds = @('Security 4720', 'Security 4741') }
    @{ Label = 'Runs as'; Field = 'TargetUserName'; RecordKinds = @('Security 4688') }
    @{ Label = 'Session account'; Field = 'TargetUserName'; RecordKinds = @('Security 4800') }
    @{ Label = 'Target account'; Field = 'TargetUserName'; RecordKinds = @(
        'Security 4625', 'Security 4649', 'Security 4723', 'Security 4724', 'Security 4738', 'Security 4742', 'Security 4768', 'Security 4771'
        'Security 4776', 'Security 4798'
    ) }
    @{ Label = 'Unlocked account'; Field = 'TargetUserName'; RecordKinds = @('Security 4767') }
    @{ Label = 'Acting account SID'; Field = 'TargetUserSid'; RecordKinds = @(
        'Security 4647', 'Security 4801', 'Security 4802', 'Security 4803'
    ) }
    @{ Label = 'Logged-off account SID'; Field = 'TargetUserSid'; RecordKinds = @('Security 4634') }
    @{ Label = 'Logged-on account SID'; Field = 'TargetUserSid'; RecordKinds = @('Security 4624', 'Security 4627', 'Security 4964') }
    @{ Label = 'Runs as SID'; Field = 'TargetUserSid'; RecordKinds = @('Security 4688') }
    @{ Label = 'Session account SID'; Field = 'TargetUserSid'; RecordKinds = @('Security 4800') }
    @{ Label = 'Target account SID'; Field = 'TargetUserSid'; RecordKinds = @('Security 4625') }
    @{ Label = 'Task XML'; Field = 'TaskContent'; RecordKinds = @('Security 4698', 'Security 4699', 'Security 4700', 'Security 4701') }
    @{ Label = 'New task XML'; Field = 'TaskContentNew'; RecordKinds = @('Security 4702') }
    @{ Label = 'Task instance ID'; Field = 'TaskInstanceId'; RecordKinds = @('TaskScheduler 200', 'TaskScheduler 201', 'TaskScheduler 202', 'TaskScheduler 328', 'TaskScheduler 329', 'TaskScheduler 330') }
    @{ Label = 'Task name'; Field = 'TaskName'; RecordKinds = @(
        'Security 4698', 'Security 4699', 'Security 4700', 'Security 4701', 'Security 4702', 'TaskScheduler 100', 'TaskScheduler 101', 'TaskScheduler 102'
        'TaskScheduler 103', 'TaskScheduler 106', 'TaskScheduler 111', 'TaskScheduler 119', 'TaskScheduler 140', 'TaskScheduler 141', 'TaskScheduler 200'
        'TaskScheduler 201', 'TaskScheduler 202', 'TaskScheduler 203', 'TaskScheduler 328', 'TaskScheduler 329', 'TaskScheduler 330'
    ) }
    @{ Label = 'Threat ID'; Field = 'Threat ID'; RecordKinds = @('Defender 1007', 'Defender 1117') }
    @{ Label = 'Threat name'; Field = 'Threat Name'; RecordKinds = @(
        'Defender 1006', 'Defender 1007', 'Defender 1008', 'Defender 1010', 'Defender 1015', 'Defender 1116', 'Defender 1117', 'Defender 1118'
        'Defender 1119'
    ) }
    @{ Label = 'Ticket encryption type'; Field = 'TicketEncryptionType'; RecordKinds = @('Security 4768', 'Security 4769', 'Security 4770') }
    @{ Label = 'Ticket options'; Field = 'TicketOptions'; RecordKinds = @('Security 4770', 'Security 4771') }
    @{ Label = 'New time zone'; Field = 'Time Zone'; RecordKinds = @('TZUtil 20001') }
    @{ Label = 'Time delta in milliseconds'; Field = 'TimeDeltaInMs'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Timestamp given'; Field = 'Timestamp'; RecordKinds = @('Defender 1013') }
    @{ Label = 'Timestamp in the record, the host''s local time'; Field = 'TimestampAsWritten'; RecordKinds = @('Defender 1013') }
    @{ Label = 'Time zone bias in minutes'; Field = 'TimeZoneBias'; RecordKinds = @('Kernel-General 1') }
    @{ Label = 'Token elevation type'; Field = 'TokenElevationType'; RecordKinds = @('Security 4688') }
    @{ Label = 'Server supports SSL'; Field = 'TraceMessage'; RecordKinds = @('RDPClient 1028') }
    @{ Label = 'User name hash'; Field = 'TraceMessage'; RecordKinds = @('RDPClient 1029') }
    @{ Label = 'Transaction ID'; Field = 'TransactionId'; RecordKinds = @('Security 4660') }
    @{ Label = 'Transmitted services'; Field = 'TransmittedServices'; RecordKinds = @('Security 4649') }
    @{ Label = 'Subtree delete'; Field = 'TreeDelete'; RecordKinds = @('Security 5141') }
    @{ Label = 'Device ID'; Field = 'UMDFDeviceInstallBegin/DeviceId'; RecordKinds = @('DriverFrameworks-UserMode 10000') }
    @{ Label = 'Driver framework version'; Field = 'UMDFDeviceInstallBegin/FrameworkVersion'; RecordKinds = @('DriverFrameworks-UserMode 10000') }
    @{ Label = 'Update'; Field = 'Update'; RecordKinds = @('MsiInstaller 1022') }
    @{ Label = 'Update source'; Field = 'Update Source'; RecordKinds = @('Defender 2001') }
    @{ Label = 'Update state'; Field = 'Update State'; RecordKinds = @('Defender 2001') }
    @{ Label = 'Acting account'; Field = 'User'; RecordKinds = @(
        'Sysmon 2', 'Sysmon 7', 'Sysmon 9', 'Sysmon 11', 'Sysmon 13', 'Sysmon 14', 'Sysmon 17', 'Sysmon 18', 'Sysmon 22', 'Sysmon 23', 'Sysmon 26'
    ) }
    @{ Label = 'Runs as'; Field = 'User'; RecordKinds = @('Sysmon 1') }
    @{ Label = 'User given'; Field = 'User'; RecordKinds = @(
        'Defender 1000', 'Defender 1001', 'Defender 1002', 'Defender 1005', 'Defender 1006', 'Defender 1007', 'Defender 1008', 'Defender 1010'
        'Defender 1013', 'Defender 2003', 'Sysmon 3', 'Sysmon 5'
    ) }
    @{ Label = 'UserAccountControl changes'; Field = 'UserAccountControl'; RecordKinds = @('Security 4720', 'Security 4738') }
    @{ Label = 'Runs as'; Field = 'UserContext'; RecordKinds = @('TaskScheduler 100', 'TaskScheduler 101', 'TaskScheduler 102', 'TaskScheduler 103', 'TaskScheduler 110') }
    @{ Label = 'Stop requested by'; Field = 'UserContext'; RecordKinds = @('TaskScheduler 330') }
    # The record does not tell whose account it is: the one the task runs as, or another.
    @{ Label = 'User given'; Field = 'UserContext'; RecordKinds = @('TaskScheduler 106') }
    @{ Label = 'User'; Field = 'UserId'; RecordKinds = @('PowerShell 4103') }
    @{ Label = 'Acting account'; Field = 'UserId'; RecordKinds = @('Windows PowerShell 800') }
    @{ Label = 'Acting account'; Field = 'UserName'; RecordKinds = @('TaskScheduler 141') }
    @{ Label = 'Logged-on account'; Field = 'UserName'; RecordKinds = @('TaskScheduler 119') }
    @{ Label = 'User given'; Field = 'UserName'; RecordKinds = @('TaskScheduler 140') }
    @{ Label = 'User principal name'; Field = 'UserPrincipalName'; RecordKinds = @(
        'Security 4720', 'Security 4738', 'Security 4741', 'Security 4742'
    ) }
    @{ Label = 'UTC time'; Field = 'UtcTime'; RecordKinds = @(
        'Sysmon 1', 'Sysmon 2', 'Sysmon 3', 'Sysmon 4', 'Sysmon 5', 'Sysmon 6', 'Sysmon 7', 'Sysmon 8', 'Sysmon 9', 'Sysmon 10', 'Sysmon 11'
        'Sysmon 13', 'Sysmon 14', 'Sysmon 15', 'Sysmon 16', 'Sysmon 17', 'Sysmon 18', 'Sysmon 22', 'Sysmon 23', 'Sysmon 26'
    ) }
    @{ Label = 'Destination address'; Field = 'Value'; RecordKinds = @('RDPClient 1102') }
    @{ Label = 'Destination host'; Field = 'Value'; RecordKinds = @('RDPClient 1024') }
    @{ Label = 'Disconnect reason code'; Field = 'Value'; RecordKinds = @('RDPClient 1026') }
    @{ Label = 'Setting concerned'; Field = 'Value'; RecordKinds = @('Defender 5013') }
    @{ Label = 'BAM time'; Field = 'ValueData'; RecordKinds = @('BAM value') }
    @{ Label = 'Program'; Field = 'ValueName'; RecordKinds = @('BAM value') }
    @{ Label = 'Hardware IDs'; Field = 'VendorIds'; RecordKinds = @('Security 6416') }
    @{ Label = 'Sysmon version'; Field = 'Version'; RecordKinds = @('Sysmon 4') }
    @{ Label = 'Product version'; Field = 'Version'; RecordKinds = @('MsiInstaller 1033') }
    @{ Label = 'Disk number'; Field = 'VhdDiskNumber'; RecordKinds = @('VHDMP 1', 'VHDMP 2') }
    @{ Label = 'Virtual disk file'; Field = 'VhdFileName'; RecordKinds = @('VHDMP 1', 'VHDMP 2') }
    @{ Label = 'Wake source detail'; Field = 'WakeSourceText'; RecordKinds = @('Power-Troubleshooter 1') }
    @{ Label = 'Wake source type'; Field = 'WakeSourceType'; RecordKinds = @('Power-Troubleshooter 1') }
    @{ Label = 'Wake time'; Field = 'WakeTime'; RecordKinds = @('Power-Troubleshooter 1', '') }
    @{ Label = 'Source host'; Field = 'Workstation'; RecordKinds = @('Security 4776') }
    @{ Label = 'Workstation in the record'; Field = 'WorkstationName'; RecordKinds = @('Security 4624', 'Security 4625', 'Security 4649') }
    # Files and folders opened, new files.
    @{ Label = 'Path'; Field = 'ItemPath'; RecordKinds = @('') }
    @{ Label = 'Volume'; Field = 'ItemVolume'; RecordKinds = @('') }
    @{ Label = 'Share'; Field = 'ItemShare'; RecordKinds = @('') }
    @{ Label = 'Drive letter of the share'; Field = 'ShareLetter'; RecordKinds = @('') }
    @{ Label = 'In the profile'; Field = 'UnknownProfile'; RecordKinds = @('') }
    @{ Label = 'First noted under this name'; Field = 'FirstNoted'; RecordKinds = @('') }
    @{ Label = 'Last noted'; Field = 'LastNoted'; RecordKinds = @('') }
    @{ Label = 'Noted at least'; Field = 'NotedAtLeast'; RecordKinds = @('') }
    @{ Label = 'Jump List of'; Field = 'ListProgram'; RecordKinds = @('') }
    @{ Label = 'File created'; Field = 'ItemCreated'; RecordKinds = @('') }
    @{ Label = 'File last modified'; Field = 'ItemModified'; RecordKinds = @('') }
    @{ Label = 'File size'; Field = 'ItemSize'; RecordKinds = @('') }
    @{ Label = 'MFT entry'; Field = 'ItemMftEntry'; RecordKinds = @('') }
    @{ Label = 'Arguments'; Field = 'ItemArguments'; RecordKinds = @('') }
    @{ Label = 'Host name in the record'; Field = 'HostInRecord'; RecordKinds = @('') }
    @{ Label = 'In the profile of'; Field = 'SID'; RecordKinds = @(
        'Recent shortcut', 'Recent shortcut, first time', 'automatic Jump List entry', 'Recent shortcut, new file', 'automatic Jump List entry, new file'
        'Recent shortcut, folder', 'Recent shortcut, folder, first time', 'automatic Jump List entry, folder'
        'Recent shortcut, folder of a file', 'Recent shortcut, folder of a file, first time', 'automatic Jump List entry, folder of a file'
    ) }
    @{ Label = 'Shortcut last modified'; Field = 'Modified'; RecordKinds = @('Recent shortcut', 'Recent shortcut, new file', 'Recent shortcut, folder') }
    @{ Label = 'Shortcut created'; Field = 'Created'; RecordKinds = @('Recent shortcut, first time', 'Recent shortcut, folder, first time') }
    @{ Label = 'Noted in a Jump List'; Field = 'LastModified'; RecordKinds = @('automatic Jump List entry', 'automatic Jump List entry, new file', 'automatic Jump List entry, folder') }
    @{ Label = 'Folder shortcut too'; Field = 'Modified'; RecordKinds = @('Recent shortcut, folder of a file') }
    @{ Label = 'Folder shortcut too'; Field = 'Created'; RecordKinds = @('Recent shortcut, folder of a file, first time') }
    @{ Label = 'Folder in a Jump List too'; Field = 'LastModified'; RecordKinds = @('automatic Jump List entry, folder of a file') }
    # Settings, Control Panel, web and app addresses opened.
    @{ Label = 'Address'; Field = 'Address'; RecordKinds = @(
        'Recent shortcut, Settings page', 'Recent shortcut, first time, Settings page', 'Jump List entry, Settings page'
        'Recent shortcut, web address', 'Recent shortcut, first time, web address', 'Jump List entry, web address'
        'Recent shortcut, app address', 'Recent shortcut, first time, app address', 'Jump List entry, app address'
    ) }
    @{ Label = 'Control Panel place'; Field = 'Address'; RecordKinds = @('Recent shortcut, Control Panel item', 'Recent shortcut, first time, Control Panel item', 'Jump List entry, Control Panel item') }
    @{ Label = 'Address that handed the snip back'; Field = 'Address'; RecordKinds = @('Recent shortcut, snip handed back', 'Recent shortcut, first time, snip handed back', 'Jump List entry, snip handed back') }
    @{ Label = 'Jump List ID'; Field = 'AppId'; RecordKinds = @(
        'Jump List entry, Settings page', 'Jump List entry, Control Panel item', 'Jump List entry, web address'
        'Jump List entry, app address', 'Jump List entry, snip handed back'
    ) }
    @{ Label = 'Shortcut created'; Field = 'Created'; RecordKinds = @(
        'Recent shortcut, first time, Settings page', 'Recent shortcut, first time, Control Panel item'
        'Recent shortcut, first time, web address', 'Recent shortcut, first time, app address'
        'Recent shortcut, first time, snip handed back'
    ) }
    @{ Label = 'First opened, by the shortcut'; Field = 'FirstOpened'; RecordKinds = @(
        'Recent shortcut, Settings page', 'Recent shortcut, first time, Settings page', 'Recent shortcut, Control Panel item'
        'Recent shortcut, first time, Control Panel item', 'Recent shortcut, web address', 'Recent shortcut, first time, web address'
        'Recent shortcut, app address', 'Recent shortcut, first time, app address', 'Recent shortcut, snip handed back'
        'Recent shortcut, first time, snip handed back'
    ) }
    @{ Label = 'Times opened, at least'; Field = 'InteractionCount'; RecordKinds = @(
        'Jump List entry, Settings page', 'Jump List entry, Control Panel item', 'Jump List entry, web address'
        'Jump List entry, app address', 'Jump List entry, snip handed back'
    ) }
    @{ Label = 'Item'; Field = 'Item'; RecordKinds = @('Recent shortcut, Control Panel item', 'Recent shortcut, first time, Control Panel item', 'Jump List entry, Control Panel item') }
    @{ Label = 'Noted in a Jump List'; Field = 'LastModified'; RecordKinds = @(
        'Jump List entry, Settings page', 'Jump List entry, Control Panel item', 'Jump List entry, web address'
        'Jump List entry, app address', 'Jump List entry, snip handed back'
    ) }
    @{ Label = 'Last opened, by the shortcut'; Field = 'LastOpened'; RecordKinds = @(
        'Recent shortcut, Settings page', 'Recent shortcut, first time, Settings page', 'Recent shortcut, Control Panel item'
        'Recent shortcut, first time, Control Panel item', 'Recent shortcut, web address', 'Recent shortcut, first time, web address'
        'Recent shortcut, app address', 'Recent shortcut, first time, app address', 'Recent shortcut, snip handed back'
        'Recent shortcut, first time, snip handed back'
    ) }
    @{ Label = 'Shortcut last modified'; Field = 'Modified'; RecordKinds = @(
        'Recent shortcut, Settings page', 'Recent shortcut, Control Panel item', 'Recent shortcut, web address'
        'Recent shortcut, app address', 'Recent shortcut, snip handed back'
    ) }
    @{ Label = 'Searched for (most likely typed in Start)'; Field = 'SearchedFor'; RecordKinds = @('Recent shortcut, web address', 'Recent shortcut, first time, web address', 'Jump List entry, web address') }
    @{ Label = 'Opened by'; Field = 'SID'; RecordKinds = @(
        'Recent shortcut, Settings page', 'Recent shortcut, first time, Settings page', 'Jump List entry, Settings page'
        'Recent shortcut, Control Panel item', 'Recent shortcut, first time, Control Panel item', 'Jump List entry, Control Panel item'
        'Recent shortcut, web address', 'Recent shortcut, first time, web address', 'Jump List entry, web address'
        'Recent shortcut, app address', 'Recent shortcut, first time, app address', 'Jump List entry, app address'
        'Recent shortcut, snip handed back', 'Recent shortcut, first time, snip handed back', 'Jump List entry, snip handed back'
    ) }
    # Folders browsed.
    # The path of a row's one place, where the Descriptor cuts it.
    @{ Label = 'Path'; Field = 'FirstOpened'; RecordKinds = @('ShellBags act') }
    @{ Label = 'Path'; Field = 'LastOpenedOrLeft'; RecordKinds = @('ShellBags act') }
    @{ Label = 'Path'; Field = 'OpenedOrLeftBy'; RecordKinds = @('ShellBags act') }
    @{ Label = 'Browsed'; Field = 'Browsed'; RecordKinds = @('ShellBags act') }
    @{ Label = 'In common'; Field = 'InCommon'; RecordKinds = @('ShellBags act') }
    @{ Label = 'Folders'; Field = 'Folders'; RecordKinds = @('ShellBags act') }
    @{ Label = 'Shell type'; Field = 'ShellType'; RecordKinds = @('ShellBags act') }
    @{ Label = 'Place'; Field = 'Where'; RecordKinds = @('ShellBags act') }
    @{ Label = 'File system'; Field = 'FileSystem'; RecordKinds = @('ShellBags act') }
    @{ Label = 'MFT entry'; Field = 'MFTEntry'; RecordKinds = @('ShellBags act') }
    @{ Label = 'MFT sequence number'; Field = 'MFTSequenceNumber'; RecordKinds = @('ShellBags act') }
    @{ Label = 'Profile'; Field = 'Profile'; RecordKinds = @('ShellBags act') }
    @{ Label = 'Opened or left by'; Field = 'SID'; RecordKinds = @('ShellBags act') }
    # Items sent to the Recycle Bin.
    @{ Label = 'Original path'; Field = 'ItemLine'; RecordKinds = @('Recycle Bin $I file') }
    @{ Label = 'Recycle Bin of'; Field = 'SID'; RecordKinds = @('Recycle Bin $I file') }
    # Shortcuts created outside the Recent folders.
    @{ Label = 'Shortcut'; Field = 'Shortcut'; RecordKinds = @('shortcut outside the Recent folders') }
    @{ Label = 'Target'; Field = 'Target'; RecordKinds = @('shortcut outside the Recent folders') }
    @{ Label = 'Arguments'; Field = 'Arguments'; RecordKinds = @('shortcut outside the Recent folders') }
    @{ Label = 'Profile'; Field = 'Profile'; RecordKinds = @('shortcut outside the Recent folders') }
    @{ Label = 'Working directory'; Field = 'WorkingDirectory'; RecordKinds = @('shortcut outside the Recent folders') }
    @{ Label = 'Place of the target'; Field = 'TargetPlace'; RecordKinds = @('shortcut outside the Recent folders') }
    @{ Label = 'Shortcut last modified'; Field = 'Modified'; RecordKinds = @('shortcut outside the Recent folders') }
    @{ Label = 'Copied at this time from a shortcut last modified'; Field = 'CopiedFrom'; RecordKinds = @('shortcut outside the Recent folders') }
    # Dialogs, entered paths, searches, RecentDocs.
    @{ Label = 'Chosen in a dialog of'; Field = 'DialogOf'; RecordKinds = @('') }
    @{ Label = 'Package'; Field = 'Package'; RecordKinds = @('OpenSavePidlMRU entry', 'OpenSavePidlMRU entry, new file') }
    @{ Label = 'Dialog used'; Field = 'OpenedOn'; RecordKinds = @('OpenSavePidlMRU entry', 'OpenSavePidlMRU entry, new file', 'LastVisitedPidlMRU entry') }
    @{ Label = 'Path'; Field = 'EnteredPath'; RecordKinds = @('') }
    @{ Label = 'Entered before this'; Field = 'EnteredBefore'; RecordKinds = @('') }
    @{ Label = 'Searched for'; Field = 'SearchTerm'; RecordKinds = @('') }
    @{ Label = 'Searched for before this'; Field = 'SearchedBefore'; RecordKinds = @('') }
    @{ Label = 'In RecentDocs'; Field = 'RecentDocs'; RecordKinds = @('') }
    @{ Label = 'In the profile of'; Field = 'SID'; RecordKinds = @('OpenSavePidlMRU entry', 'OpenSavePidlMRU entry, new file', 'LastVisitedPidlMRU entry', 'TypedPaths key', 'WordWheelQuery key') }
    # Documents opened or saved in Office.
    @{ Label = 'Opened or saved'; Field = 'OpenedOrSaved'; RecordKinds = @('Office File MRU entry', 'Office shortcut', 'Office shortcut, first time') }
    @{ Label = 'Application'; Field = 'OfficeApplication'; RecordKinds = @('Office File MRU entry', 'Office File MRU entry, new file', 'Office TrustRecords value') }
    @{ Label = 'Office account key'; Field = 'OfficeAccountKey'; RecordKinds = @('Office File MRU entry', 'Office File MRU entry, new file') }
    @{ Label = 'Closed, in the host''s local time'; Field = 'ClosedLocalTime'; RecordKinds = @('Word Reading Locations key') }
    @{ Label = 'State, meaning not known'; Field = 'EnabledState'; RecordKinds = @('Office TrustRecords value') }
    @{ Label = 'Name in TrustRecords'; Field = 'NameInRecord'; RecordKinds = @('Office TrustRecords value') }
    @{ Label = 'In the profile of'; Field = 'SID'; RecordKinds = @(
        'Office File MRU entry', 'Office File MRU entry, new file', 'Office shortcut', 'Office shortcut, new file', 'Office shortcut, first time'
        'Office shortcut, new file, first time', 'Word Reading Locations key', 'Office TrustRecords value'
    ) }
    @{ Label = 'Noted in File MRU'; Field = 'EntryTime'; RecordKinds = @('Office File MRU entry', 'Office File MRU entry, new file') }
    @{ Label = 'Office''s own shortcut last modified'; Field = 'Modified'; RecordKinds = @('Office shortcut', 'Office shortcut, new file') }
    @{ Label = 'Office''s own shortcut created'; Field = 'Created'; RecordKinds = @('Office shortcut, first time', 'Office shortcut, new file, first time') }
    # USB disks.
    @{ Label = 'Model'; Field = 'DiskModel'; RecordKinds = @('') }
    @{ Label = 'Manufacturer'; Field = 'DiskMaker'; RecordKinds = @('') }
    @{ Label = 'Device'; Field = 'DeviceId'; RecordKinds = @('Partition 1006', 'USB disk first installed, by the registry', 'USB disk last connected, by the registry'
        'USB disk there at a start of Windows, by the registry', 'USB disk last removed, by the registry') }
    @{ Label = 'Size'; Field = 'DiskSize'; RecordKinds = @('') }
    @{ Label = 'Serial number'; Field = 'DiskSerial'; RecordKinds = @('') }
    @{ Label = 'ID made by Windows'; Field = 'IdMadeByWindows'; RecordKinds = @('') }
    @{ Label = 'Volume name'; Field = 'VolumeName'; RecordKinds = @('') }
    @{ Label = 'Volume serial number'; Field = 'VolumeSerial'; RecordKinds = @('') }
    @{ Label = 'Drive letter, last one known'; Field = 'DriveLetter'; RecordKinds = @('') }
    @{ Label = 'First connected, on record'; Field = 'FirstConnected'; RecordKinds = @('') }
    @{ Label = 'Still connected at'; Field = 'StillThere'; RecordKinds = @('') }
    @{ Label = 'Signed in while it was connected'; Field = 'SignedIn'; RecordKinds = @('') }
    @{ Label = 'First installed, by the registry'; Field = 'FirstInstalled'; RecordKinds = @('USB disk first installed, by the registry', 'USB disk first installed, by the registry beside an event') }
    @{ Label = 'Last connected, by the registry'; Field = 'LastConnected'; RecordKinds = @('USB disk last connected, by the registry', 'USB disk there at a start of Windows, by the registry', 'USB disk last connected, by the registry beside an event') }
    @{ Label = 'Last removed, by the registry'; Field = 'LastRemoved'; RecordKinds = @('USB disk last removed, by the registry', 'USB disk last removed that was there at a start of Windows, by the registry', 'USB disk last removed, by the registry beside an event') }
    # Autostart entries' starts.
    @{ Label = 'Command (as logged, most often its end alone)'; Field = 'Command'; RecordKinds = @($AutostartStartKinds) }
    @{ Label = 'Signed in'; Field = 'Header/UserId'; RecordKinds = @($AutostartStartKinds) }
    @{ Label = 'Process ID'; Field = 'PID'; RecordKinds = @($AutostartStartKinds) }
    @{ Label = 'Autostart entry'; Field = 'AutostartEntry'; RecordKinds = @('') }
    @{ Label = 'Tie to the entry'; Field = 'EntryTie'; RecordKinds = @('') }
    @{ Label = 'Who set the entry'; Field = 'EntrySetBy'; RecordKinds = @('') }
)

# Stage 3: 5-csv/one-walk
# The noise file's columns (ADR 0011): the timeline's, and the noise rule.
$NoiseColumns = @(
    'Time (UTC)', 'Time (host local)', 'Criticality', 'Host', 'Account', 'Attribution', 'Tactics'
    'Descriptor', 'Details', 'Techniques', 'Indicator match', 'Caveats', 'Time label', 'Noise rule', 'Source'
)

# The columns of the programs output (ADR 0011).
$ProgramsColumns = @(
    'Program', 'Criticality', 'Indicator match', 'Host', 'Account', 'Named by', 'SHA-1', 'Size', 'File modified (UTC)', 'Caveats', 'Source'
)

function New-OutputFile {
    # One of the analyser's output files, for $Run.Outputs: its name, its full
    # path, its form, whether it takes the rows a noise rule dropped or the
    # others, its columns, and the rows written, which its writer counts.
    # Forms: 'csv'; 'jsonl', JSON Lines; 'ods', a workbook; 'ods-part', the
    # rows of a workbook's sheet until it is put together (Add-OdsSheet);
    # 'folder', the values folder (src\ValueFiles.cs), its Rows its files.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([string]$Name, [string]$Path, [ValidateSet('csv', 'jsonl', 'ods', 'ods-part', 'folder')][string]$Form, [bool]$Noise, [string[]]$Columns)
    return @{ Name = $Name; Path = $Path; Form = $Form; Noise = $Noise; Columns = $Columns; Rows = 0 }
}

# Stage 3: 5-csv/one-walk

function Get-AskedForm {
    # The forms the outputs' rows are written in: CSV unless -NoCsv, the
    # workbooks' part files with -Ods, JSON Lines with -JsonLines. JSON Lines
    # last: the overview has more lines in it than in the others
    # (Invoke-OverviewOutput). Pure.
    param([hashtable]$Arguments)
    if (-not $Arguments.ContainsKey('NoCsv')) { 'csv' }
    if ($Arguments.ContainsKey('Ods')) { 'ods-part' }
    if ($Arguments.ContainsKey('JsonLines')) { 'jsonl' }
}

function New-RunOutputFile {
    # The file of an output in that form, in the run folder (New-OutputFile).
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Makes a hashtable in memory; changes nothing outside it.')]
    param([hashtable]$Run, [string]$HostName, [string]$Output, [string]$Form, [bool]$Noise, [string[]]$Columns)
    $name = Get-OutputFileName -HostName $HostName -Output $Output -Extension $Form
    $file = New-OutputFile -Name $name -Path (Join-Path $Run.Folder $name) -Form $Form -Noise $Noise -Columns $Columns
    if ($Form -ceq 'ods-part') { Add-OdsSheet -File $file -Output $Output -HostName $HostName }
    return $file
}

function Get-RowOutputFile {
    # The files one walk of rows writes, in each form asked for (Get-AskedForm)
    # that the step can write (-Forms); of each the output's file, of the rows
    # not dropped, and its noise file, of the dropped ones. Each is added to
    # $Run.Outputs here, before any is opened, so that a run that stops finds
    # it.
    param([hashtable]$Run, [string]$Output, [string]$NoiseOutput, [string[]]$Columns, [string[]]$NoiseColumns, [string[]]$Forms)
    $files = [System.Collections.Generic.List[object]]::new()
    foreach ($form in (Get-AskedForm -Arguments $Run.Arguments)) {
        if ($Forms -cnotcontains $form) { continue }
        foreach ($noise in $false, $true) {
            if ($noise) { $outputName = $NoiseOutput; $header = $NoiseColumns } else { $outputName = $Output; $header = $Columns }
            $file = New-RunOutputFile -Run $Run -HostName $Run.HostFacts['Name'] -Output $outputName -Form $form -Noise $noise -Columns $header
            $Run.Outputs += $file
            $files.Add($file)
        }
    }
    return ,$files
}

function Write-RowOutput {
    # One walk of the rows, in the order given. -ToParts gives a row's parts,
    # made once, @{ Cells = string[]; Exact = an ordered dictionary of what
    # JSON Lines holds otherwise than the cell, or $null }; they go to every
    # file of -Files whose Noise is whether the row's DroppedBy is not ''. A
    # noise file's cells have DroppedBy before the last one, Source. CSV is
    # CR LF with a header, JSON Lines and a workbook's part file LF with none;
    # all UTF-8 without BOM. A file already there is never written over. Each file's Rows counts its
    # rows. All files are closed, or all those made are removed: a part of an
    # output would read as a whole one (ADR 0011). -ToParts sees this
    # function's variables: its own must not take the same names. The timeline
    # and the noise file are src\TimelineWriter.cs's.
    param($Rows, $Files, [scriptblock]$ToParts)
    $utf8WithoutBom = New-Object System.Text.UTF8Encoding -ArgumentList $false
    $opened = [System.Collections.Generic.List[object]]::new()
    $whole = $false
    try {
        foreach ($file in $Files) {
            $stream = [System.IO.File]::Open($file['Path'], [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
            $writer = New-Object System.IO.StreamWriter -ArgumentList $stream, $utf8WithoutBom
            $opened.Add(@{ File = $file; Writer = $writer })
            if ($file['Form'] -ceq 'csv') {
                $writer.NewLine = "`r`n"
                $writer.WriteLine((Format-CsvLine -Cells $file['Columns']))
            } else {
                $writer.NewLine = "`n"
            }
        }
        foreach ($row in $Rows) {
            $parts = & $ToParts $row
            $noise = $row['DroppedBy'] -cne ''
            $cells = $parts['Cells']
            if ($noise) {
                # The noise rule stands before Source, the last cell (ADR 0011).
                $last = $cells.Length - 1
                $withRule = [string[]]::new($cells.Length + 1)
                [Array]::Copy($cells, $withRule, $last)
                $withRule[$last] = $row['DroppedBy']
                $withRule[$last + 1] = $cells[$last]
                $cells = $withRule
            }
            foreach ($open in $opened) {
                $file = $open['File']
                if ($file['Noise'] -ne $noise) { continue }
                if ($file['Form'] -ceq 'csv') {
                    $open['Writer'].WriteLine((Format-CsvLine -Cells $cells))
                } elseif ($file['Form'] -ceq 'ods-part') {
                    # The helper itself: a function call a row would cost more than the row.
                    $open['Writer'].WriteLine($file['RowText'].Of($cells, $null))
                } else {
                    $object = ConvertTo-CellObject -Columns $file['Columns'] -Cells $cells -Exact $parts['Exact']
                    $open['Writer'].WriteLine((ConvertTo-JsonText -Value $object))
                }
                $file['Rows']++
            }
        }
        # Closing writes what is still held: a failure there is the walk's.
        foreach ($open in $opened) { $open['Writer'].Dispose() }
        $whole = $true
    } finally {
        if (-not $whole) {
            foreach ($open in $opened) {
                # The walk's own failure is the one that stands; a file that
                # stays is Remove-RunOutput's to name.
                try { $open['Writer'].Dispose() } catch { $null = $_ }
                try {
                    [System.IO.File]::Delete($open['File']['Path'])
                    $open['File']['Removed'] = $true
                } catch { $null = $_ }
            }
        }
    }
}

# Stage 2: 5-csv
# The timeline's CSV (ADR 0011): UTF-8 without a byte order mark, CR LF,
# every cell quoted (Format-CsvLine). The writer and the cells' text are the
# noise file's too, and the accounts output's when it comes.

function ConvertTo-CellText {
    # A value as a CSV cell holds it: every control character below U+0020
    # bar tab as its control picture (U+2400 plus its code), a line break's
    # CR and LF among them. -KeepLineBreaks, for Details alone: a CR LF or an
    # LF is a line break, written CR LF, and a lone CR is not. Pure.
    param([string]$Text, [bool]$KeepLineBreaks)
    $pictured = '[\x00-\x08\x0A-\x1F]'
    if ($KeepLineBreaks) {
        $Text = $Text.Replace("`r`n", "`n")
        $pictured = '[\x00-\x08\x0B-\x1F]'
    }
    $Text = [regex]::Replace($Text, $pictured, { param($found) [string][char](0x2400 + [int][char]$found.Value) })
    if ($KeepLineBreaks) { $Text = $Text.Replace("`n", "`r`n") }
    return $Text
}

function Get-RowCount {
    # The actions, one of -Rows each, counted once, for the verdict and the
    # overview; TimelineRows and NoiseRows alone are of the rows written of them
    # (Get-WrittenRow), NoEnd of those with a first row and no end to give a last
    # one. Every count but Dropped and NoiseRows is of those not dropped, bar MarginRecords, which counts
    # the records of -Records kept on the date window's margin, in a row or
    # not. ByCaveat: the rows that carry each caveat, its text taken without
    # what stands in brackets, or what follows $RunBoxSignCaveat,
    # $SetBackCaveat, $NetworkLogonAloneCaveat or $ProgramCredentialsAloneCaveat.
    # UnknownZoneByFile: under the file its first
    # record was read from, by its path on the host where it has one. Accounts: of the rows attributed by active window. The
    # dictionaries are in the order first met. Pure.
    param($Rows, $Records)
    $byCaveat = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $byFile = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $byCriticality = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    $accounts = [System.Collections.Generic.List[int]]::new()
    $counted = 0; $dropped = 0; $marginRecords = 0; $marginRows = 0; $withMatch = 0; $noPlace = 0
    $timelineRows = 0; $noiseRows = 0; $noEnd = 0
    foreach ($record in $Records) { if ($record['Placement'] -ceq 'KeptOnMargin') { $marginRecords++ } }
    foreach ($row in $Rows) {
        $written = 1
        if ($null -ne $row['OtherRow'] -and -not $row['OutsideWindow'] -and -not $row['OtherRow']['OutsideWindow']) { $written = 2 }
        if ($row['DroppedBy'] -cne '') { $dropped++; $noiseRows += $written; continue }
        $counted++
        $timelineRows += $written
        if ($row['Part'] -ceq 'only') { $noEnd++ }
        if ($row['Caveats'].Count -gt 0) {
            $texts = [System.Collections.Generic.HashSet[string]]::new()
            foreach ($caveat in $row['Caveats']) {
                if ($caveat.StartsWith($RunBoxSignCaveat, [StringComparison]::Ordinal)) { $caveat = $RunBoxSignCaveat }
                if ($caveat.StartsWith($SetBackCaveat, [StringComparison]::Ordinal)) { $caveat = $SetBackCaveat }
                if ($caveat.StartsWith($NetworkLogonAloneCaveat, [StringComparison]::Ordinal)) { $caveat = $NetworkLogonAloneCaveat }
                if ($caveat.StartsWith($ProgramCredentialsAloneCaveat, [StringComparison]::Ordinal)) { $caveat = $ProgramCredentialsAloneCaveat }
                # Brackets within brackets go from the inside out.
                do { $before = $caveat; $caveat = $before -creplace ' \([^()]*\)', '' } while ($caveat -cne $before)
                if ($texts.Add($caveat)) { $byCaveat[$caveat] = 1 + $byCaveat[$caveat] }
            }
        }
        if ($null -ne $row['Time'] -and -not $row['TimeKnownUtc']) {
            $file = $row['Records'][0]['File']
            $path = $file['HostPath']
            if ($null -eq $path) { $path = $file['InputPath'] }
            $byFile[$path] = 1 + $byFile[$path]
        }
        if ($row['Placement'] -ceq 'KeptOnMargin') { $marginRows++ }
        if ($row['Matches'].Count -gt 0) { $withMatch++ }
        $criticality = $row['Criticality']
        $byCriticality[$criticality] = 1 + $byCriticality[$criticality]
        if ($row['OrderTicks'] -eq -1) { $noPlace++ }
        if ($row['AttributionBasis'] -ceq 'active window') { $accounts.Add($row['Accounts'].Count) }
    }
    $median = [double]0
    $largest = 0
    if ($accounts.Count -gt 0) {
        $accounts.Sort()
        # The middle one, or the mean of the two in the middle.
        $middle = ($accounts.Count - 1) / 2
        $median = [double]($accounts[[int][Math]::Floor($middle)] + $accounts[[int][Math]::Ceiling($middle)]) / 2
        $largest = $accounts[$accounts.Count - 1]
    }
    return @{
        Rows = $counted; TimelineRows = $timelineRows; Dropped = $dropped; NoiseRows = $noiseRows; NoEnd = $noEnd; ByCaveat = $byCaveat; UnknownZoneByFile = $byFile
        MarginRecords = $marginRecords; MarginRows = $marginRows; WithMatch = $withMatch
        ByCriticality = $byCriticality; NoPlace = $noPlace; Accounts = @{ Median = $median; Largest = $largest }
    }
}

function Get-OutputFileName {
    # <host>_<output>.<extension>, every character of the host's name other
    # than a letter or a decimal digit, of any script, and - written _; with
    # no host's name, <output>.<extension> (ADR 0011). -Extension has no dot.
    # Pure.
    param([string]$HostName, [string]$Output, [string]$Extension)
    $name = $Output + '.' + $Extension
    if ($HostName -eq '') { return $name }
    $part = [System.Text.StringBuilder]::new()
    for ($i = 0; $i -lt $HostName.Length; $i++) {
        # A letter outside the basic plane is two chars.
        $width = 1
        if ([char]::IsSurrogatePair($HostName, $i)) { $width = 2 }
        $kept = $HostName[$i] -eq '-' -or [char]::IsLetter($HostName, $i) -or [char]::IsDigit($HostName, $i)
        if ($kept) { $null = $part.Append($HostName, $i, $width) } else { $null = $part.Append('_') }
        $i += $width - 1
    }
    return $part.ToString() + '_' + $name
}

function Invoke-RowCount {
    # The step 'counting the rows'.
    param([hashtable]$Run)
    $Run.RowCounts = Get-RowCount -Rows $Run.Rows -Records $Run.Records
}

function Invoke-TimelineOutput {
    # The step 'writing the timeline and the noise file': every row, the last of
    # an action with two ends among them (Get-WrittenRow), sorted once, to <host>_timeline or, where a noise rule dropped it, to
    # <host>_noise, in the run folder, in each form asked for, every file named
    # with its rows in the run log. A long value goes to a file of its own
    # (src\ValueFiles.cs). What is written of a row but its Descriptor is made
    # in C#, src\TimelineWriter.cs's. The outputs are not hashed (ADR 0009).
    param([hashtable]$Run)
    $files = Get-RowOutputFile -Run $Run -Output 'timeline' -NoiseOutput 'noise' -Columns $TimelineColumns -NoiseColumns $NoiseColumns -Forms 'csv', 'ods-part', 'jsonl'
    if ($files.Count -eq 0) { return }
    $stop = [System.Threading.CancellationToken]::None
    if ($null -ne $Run.Progress.Stop) { $stop = $Run.Progress.Stop.Token }
    $counts = $Run.Progress.Counts
    if ($null -eq $counts) { $counts = [long[]]@(0, 0) }
    $piecesByAction = Group-TableRow -Rows (Join-OwnTableRow -Held $DescriptorPieces -Own $OwnDescriptorPieces -Order 'Piece') -Field 'Action'
    $kindsByName = Group-TableRow -Rows $ActionKinds -Field 'Name'
    $sidTables = @{ NameOfSid = $Run.NameOfSid; LoneSidFields = (Get-LoneSidField -FieldRoles $FieldRoles -OtherRecordKinds $OtherRecordKinds) }
    $sidTables.AccountDomains = $Run.AccountDomains
    $sidTables.AccountFields = Get-QualifiedNameField -FieldRoles $FieldRoles
    $null = $sidTables.LoneSidFields.Add($SrumUse['RecordKind'] + "`n" + $SrumUse['SidField'])
    $pathTables = @{ PathFields = Get-ProgramPathField -ProgramFields $ProgramFields -SharedFieldNames $SharedFieldNames -ProgramPathFields $ProgramPathFields -OtherPathFields $OtherPathFields }
    $pathTables.FolderTests = Get-FolderTest -Tests $IndicatorTests -Cases $KnownNormalCases -PathFields $pathTables.PathFields

    $rows = Get-WrittenRow -Rows $Run.Rows
    $shownRows = [object[]]::new($rows.Count)
    $descriptors = [string[]]::new($rows.Count)
    for ($i = 0; $i -lt $shownRows.Length; $i++) {
        # Of the action, whichever of its rows this is.
        if ($rows[$i]['Part'] -ceq 'last') { $shownRows[$i] = Get-ShownRow -Row $rows[$i]['OtherRow'] } else { $shownRows[$i] = Get-ShownRow -Row $rows[$i] }
        $descriptors[$i] = Get-RowDescriptor -Row $shownRows[$i] -Part $rows[$i]['Part'] -Pieces $piecesByAction -ActionKinds $kindsByName @sidTables @pathTables
    }

    $detailTables = Get-DetailTable -PiecesByAction $piecesByAction -KindsByName $kindsByName -SidTables $sidTables -LogonSessions $Run.LogonSessions `
        -WindowsFolder $Run.HostFacts['SystemRoot'] -PathFields $pathTables.PathFields
    $rowSources = $CompiledHelperTypes['RowSources']::new((Get-FileNameCount -Files $Run.FilesToRead))
    $valuesFolder = Join-Path $Run.Folder 'values'
    $valueFiles = $CompiledHelperTypes['ValueFiles']::new((ConvertTo-ExtendedLengthPath $valuesFolder), $LongValueLength, $ValueFileLabelLength)
    $writer = $CompiledHelperTypes['TimelineWriter']::new($detailTables, $CompiledHelperTypes['ExaminedHost']::new($Run.HostFacts), $rowSources, $valueFiles, $OdsShownCharacters)
    try {
        $writer.Write($rows, $shownRows, $descriptors, $files, $counts, $stop)
    } finally {
        # Where the writing failed too, so that a run that stops removes them.
        if ($valueFiles.Files.Count -gt 0) { Add-ValueFileOutput -Run $Run -Folder $valuesFolder -Files $valueFiles.Files }
    }
    $Run.DetailsCalcCuts = $writer.DetailsCalcCuts.ToArray()

    $dropped = 0
    foreach ($row in $Run.Rows) { if ($row['DroppedBy'] -cne '') { $dropped++ } }
    foreach ($kind in @{ Label = 'Timeline'; Noise = $false; Actions = $Run.Rows.Count - $dropped }, @{ Label = 'Noise file'; Noise = $true; Actions = $dropped }) {
        $lines = @()
        $written = 0
        foreach ($file in $files) { if ($file['Noise'] -eq $kind.Noise) { $lines += $file['Name']; $written = $file['Rows'] } }
        $lines += 'actions: ' + (Format-Count $kind.Actions)
        $lines += 'rows: ' + (Format-Count $written)
        Add-RunLogField -Run $Run -Label $kind.Label -Value ($lines -join "`n")
    }
    if ($Run.DetailsCalcCuts.Count -gt 0) {
        $lines = @('rows whose Details passes {0} characters, by time and source;' -f (Format-Count $OdsShownCharacters)) +
            'Calc shows the start of such a cell, which holds it whole:' + $Run.DetailsCalcCuts
        Add-RunLogField -Run $Run -Label 'Long Details' -Value ($lines -join "`n")
    }
}

function Get-DetailTable {
    # The tables a row's Details are made by, as src\DetailTables.cs reads them.
    # -PiecesByAction, -KindsByName, -SidTables and -PathFields are the
    # Descriptor's too.
    param($PiecesByAction, $KindsByName, [hashtable]$SidTables, $LogonSessions, [string]$WindowsFolder,
        $PathFields = [System.Collections.Generic.Dictionary[string, string]]::new())
    $ownDetails = @($OwnDetailFields; Get-OwnDetailRow -Order $OwnDetailOrder -Held $DetailFields)
    $tables = @{
        DetailFields          = Group-TableRow -Rows (Join-OwnTableRow -Held $DetailFields -Own $ownDetails -Order 'Rank') -Field 'Action'
        Pieces                = $PiecesByAction
        AttributionFields     = Group-TableRow -Rows $AttributionFields -Field 'Action'
        BroaderActions        = Group-TableRow -Rows $BroaderActions -Field 'Narrower'
        FieldRoles            = Group-TableRow -Rows $FieldRoles -Field 'RecordKind'
        SpecialValues         = Group-TableRow -Rows $SpecialValues -Field 'RecordKind'
        TimeFields            = Group-TableRow -Rows $TimeFields -Field 'RecordKind'
        KindTests             = Group-TableRow -Rows (Get-HostKindTest -Tests $RecordKindTests -WindowsFolder $WindowsFolder) -Field 'RecordKind'
        ActionKinds           = $KindsByName
        OpenValueLabels       = $OpenValueLabels
        ActionPeriods         = $ActionPeriods
        FieldLabels           = Get-FieldLabelTable -Rows $FieldLabels
        ValueMeanings         = Get-ValueMeaningTable -Rows $ValueMeanings
        MessageReferences     = Get-MessageReferenceTable -Rows $MessageReferences
        MessageTexts          = Get-MessageTextTable -Rows $MessageTexts
        LogonTypeOfLogoff     = Get-LogonTypeOfLogoff -Sessions $LogonSessions
        ReturnCode            = $ReturnCode
        BugCheckCode          = $BugCheckCode
        DescriptorValueLength = $DescriptorValueLength
        PathFields            = $PathFields
    }
    return $CompiledHelperTypes['DetailTables']::new($tables + $SidTables)
}

function Get-ProgramPart {
    # One line of the programs output as Write-RowOutput takes it: @{ Cells;
    # Exact }, a cell each of $ProgramsColumns; in JSON Lines a cell of several
    # values is an array, and Records says where each entry stands in the tool
    # output. The path is written as the ShimCache or MUICache has it, where one
    # does: Amcache's and RecentFileCache's are in lower case. -NameOfSid:
    # $Run.NameOfSid; -RowSources: src\RowSources.cs's. Pure.
    param([hashtable]$Line, [string]$HostName, $NameOfSid, [bool]$KnownUtc, $RowSources)
    $entries = $Line['Entries']
    $program = ''
    foreach ($name in 'ShimCache', 'MUICache', 'Amcache', 'RecentFileCache') {
        foreach ($entry in $entries) { if ($program.Length -eq 0 -and $entry['Source'] -ceq $name) { $program = $entry['Text'] } }
    }
    if ($program.Length -eq 0) { $program = 'not determined (Amcache gives no path)' }
    $lists = @{}
    foreach ($name in 'Users', 'Hashes', 'Sizes', 'Times') { $lists[$name] = [System.Collections.Generic.List[string]]::new() }
    foreach ($entry in $entries) {
        $user = ''; $hash = ''; $time = ''
        if ($null -ne $entry['User']) {
            $user = $entry['User']['Folder']
            if ($null -ne $NameOfSid -and $entry['User']['Sid'].Length -gt 0) {
                # The last name it had: a line has no time.
                $name = $NameOfSid.Find($entry['User']['Sid'], -1)
                if ($null -ne $name) { $user = $name }
            }
        }
        if ($entry['WholeHash']) { $hash = $entry['Hash'] }
        if ($null -ne $entry['Modified']) { $time = ConvertTo-TimeText -Time $entry['Modified'] -KnownUtc $true }
        foreach ($pair in @('Users', $user), @('Hashes', $hash), @('Sizes', $entry['Size']), @('Times', $time)) {
            if ($pair[1].Length -gt 0 -and -not $lists[$pair[0]].Contains($pair[1])) { $lists[$pair[0]].Add($pair[1]) }
        }
    }
    $level = '6 not stated'
    $matched = [string[]]@()
    if ($Line['Matches'].Count -gt 0) { $level = $Line['Matches'][0]['Criticality']; $matched = [string[]]@(foreach ($one in $Line['Matches']) { $one['Name'] }) }
    $row = New-Row -Actions $NoStrings -Records @(foreach ($entry in $entries) { $entry['Record'] }) -Traces $NoObjects
    $names = @(foreach ($entry in $entries) { $entry['Source'] })
    $namedBy = [string[]]@(foreach ($source in $ProgramSources) { if ($names -ccontains $source['Name']) { $source['Name'] } })
    $given = @(
        $program, $level, $matched, [string[]]@($HostName), $lists['Users'].ToArray(), $namedBy, $lists['Hashes'].ToArray(), $lists['Sizes'].ToArray(), $lists['Times'].ToArray()
        (Get-ProgramCaveat -Line $Line -KnownUtc $KnownUtc), $RowSources.EntriesOf($row)
    )
    $cells = [string[]]::new($given.Count)
    $exact = [System.Collections.Specialized.OrderedDictionary]::new([System.StringComparer]::Ordinal)
    for ($i = 0; $i -lt $cells.Length; $i++) {
        $exact[$ProgramsColumns[$i]] = $given[$i]
        $cells[$i] = ConvertTo-CellText -Text ($given[$i] -join '; ') -KeepLineBreaks $false
    }
    $exact['Records'] = [object[]]@(foreach ($entry in $entries) { Get-RecordLocator -Record $entry['Record'] -CrossReferenced $false })
    return @{ Cells = $cells; Exact = $exact }
}

function Get-ProgramMatchCount {
    # How many of -Lines, those of the programs output, a case indicator matched
    # and how many an indicator, a line with both in each: @{ OfCase; OfSign;
    # Levels }, Levels each criticality of the second to its lines, the highest
    # first. Pure.
    param($Lines)
    $counts = @{ OfCase = 0; OfSign = 0; Levels = [System.Collections.Generic.SortedDictionary[string, int]]::new([System.StringComparer]::Ordinal) }
    foreach ($line in $Lines) {
        if (@($line['Matches'] | Where-Object { $_['Indicator'] -ceq '' }).Count -gt 0) { $counts['OfCase']++ }
        # In the order they speak, so the first has the line's level of these.
        $signs = @($line['Matches'] | Where-Object { $_['Indicator'] -cne '' })
        if ($signs.Count -eq 0) { continue }
        $counts['OfSign']++
        $level = $signs[0]['Criticality']
        if (-not $counts['Levels'].ContainsKey($level)) { $counts['Levels'][$level] = 0 }
        $counts['Levels'][$level]++
    }
    return $counts
}

function Invoke-ProgramsOutput {
    # The step 'writing the programs output': the lines, those with a match
    # first, by their level, then by path, to <host>_programs in the run folder,
    # in each form asked for. What came of every entry read is in the run log;
    # entries that do not add up fail Processing.
    param([hashtable]$Run)
    $files = @(foreach ($form in (Get-AskedForm -Arguments $Run.Arguments)) {
            New-RunOutputFile -Run $Run -HostName $Run.HostFacts['Name'] -Output 'programs' -Form $form -Noise $false -Columns $ProgramsColumns
        })
    # Each before it is opened, so that a run that stops finds it.
    $Run.Outputs += $files
    $examined = [string]$Run.HostFacts['Name']
    if ($examined -ceq '') { $examined = 'not determined (' + $Run.HostFacts['NameReason'] + ')' }
    $source = @($ProgramSources | Where-Object { $_['Name'] -ceq 'Amcache' })[0]
    $amcacheUtc = $null -ne $Run.UtcFields -and $Run.UtcFields.Contains($source['RecordKind'] + '|' + $source['TimeField'])
    $rowSources = $CompiledHelperTypes['RowSources']::new((Get-FileNameCount -Files $Run.FilesToRead))
    $lines = [object[]]@($Run.ProgramLines)
    $keys = [string[]]@(foreach ($line in $lines) {
            $level = ''
            if ($line['Matches'].Count -gt 0) { $level = $line['Matches'][0]['Criticality'] }
            [string][int]($level -ceq '') + $level + [char]0 + $line['Entries'][0]['Text'].ToUpperInvariant() + [char]0 + $line['Entries'][0]['Installation'] + [char]0 + $line['Note']
        })
    [Array]::Sort([Array]$keys, [Array]$lines, [System.Collections.IComparer][System.StringComparer]::Ordinal)
    Write-RowOutput -Rows $lines -Files $files -ToParts {
        param($row)
        Get-ProgramPart -Line $row -HostName $examined -NameOfSid $Run.NameOfSid -KnownUtc $amcacheUtc -RowSources $rowSources
    }

    $said = @(foreach ($file in $files) { $file['Name'] })
    $matched = Get-ProgramMatchCount -Lines $lines
    $said += 'programs: {0}, with a case indicator: {1}, with an indicator: {2}' -f (Format-Count $lines.Count), (Format-Count $matched['OfCase']), (Format-Count $matched['OfSign'])
    $read = @{ Amcache = 0; ShimCache = 0; MUICache = 0; RecentFileCache = 0 }
    if ($null -ne $Run.RecordsByKind) {
        $read['Amcache'] = @($Run.ToolRecords['AmcacheParser'] | Where-Object { $null -ne $_ }).Count
        $read['ShimCache'] = @($Run.ToolRecords['AppCompatCacheParser'] | Where-Object { $null -ne $_ }).Count
        $read['MUICache'] = @($Run.HiveRecords | Where-Object { $null -ne $_ -and $_['Values']['Category'] -ceq 'MUICache' }).Count
        foreach ($record in $Run.ToolRecords['RecentFileCacheParser']) { if ($null -ne $record) { $read['RecentFileCache'] += @($record['Values']['FileNames']).Count } }
    }
    $counts = Get-ProgramCount -Entries $Run.ProgramEntries
    foreach ($source in $ProgramSources) {
        $name = $source['Name']
        if ($read[$name] -eq 0) { continue }
        $said += '{0}, entries read: {1}' -f $name, (Format-Count $read[$name])
        $accounted = 0
        foreach ($fate in $ProgramEntryFates) {
            $number = $counts[$name][$fate['Fate']]
            $accounted += $number
            if ($number -gt 0) { $said += '  {0}: {1}' -f $fate['Words'], (Format-Count $number) }
        }
        if ($accounted -eq $read[$name]) { continue }
        $problem = '{0}''s entries read: {1}, in a row, in the programs output or left out for a known reason: {2}' -f $name, (Format-Count $read[$name]), (Format-Count $accounted)
        $said += 'FAIL: ' + $problem
        $Run.ProcessingProblems = @($Run.ProcessingProblems) + $problem
        $Run.ProcessingStatus = 'FAIL'
    }
    Add-RunLogField -Run $Run -Label 'Programs' -Value ($said -join "`n")
}
