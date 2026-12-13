function writetable(T,inputFilename,varargin)
%   Run "doc writetable" for more information.

%   Copyright 2012-2025 The MathWorks, Inc.

    import matlab.io.internal.interface.suggestWriteFunctionCorrection
    import matlab.io.internal.interface.validators.validateWriteFunctionArgumentOrder
    import matlab.io.internal.vfs.validators.validateCloudEnvVariables;
    import matlab.internal.datatypes.validateLogical

    if nargin == 0
        error(message("MATLAB:minrhs"));
    elseif nargin < 2
        tablename = inputname(1);
        if isempty(tablename)
            tablename = "table";
        end
        inputFilename = tablename + ".txt";
    end

    [T, inputFilename, varargin{:}] = convertStringsToChars(T,inputFilename,varargin{:});

    validateWriteFunctionArgumentOrder(T, inputFilename, "writetable", "table", @istable);

    if ~istable(T)
        suggestWriteFunctionCorrection(T, "writetable");
    end

    if ~ischar(inputFilename) || ~(strlength(inputFilename) ~= 0)
        error(message("MATLAB:virtualfileio:path:cellWithEmptyStr","filename"));
    end

    if ~isfile(inputFilename)
        % Don't try to create files with leading/trailing spaces.
        % If one happens to exist, we should still use that info
        % and not strip the spaces.
        try
            inputFilename = strip(inputFilename);
        catch
            % Let errors pick this up later.
        end
    end

    % second input is not really optional with NV-pairs.
    if nargin > 2 && mod(nargin,2) > 0
        error(message("MATLAB:table:write:NoFileNameWithParams"));
    end

    if nargin < 2
        suppliedArgs = {"WriteVariableNames",true, "WriteRowNames",false};
        type = 'text';
    else
        pnames = {'FileType'};
        dflts =  {'auto'};
        [type,supplied,suppliedArgs] = matlab.internal.datatypes.parseArgs(pnames, dflts, varargin{:});

        % [~,name,ext] = fileparts(inputFilename);
        [name,ext] = matlab.io.internal.urlParts(inputFilename);

        isThisAGoogleSheet = matlab.io.internal.common.validators.isGoogleSheet(inputFilename);


        assertNoBlankFileName(inputFilename,name,isThisAGoogleSheet)

        if ~ischar(type) && ~(isstring(type) && isscalar(type))
            error(message("MATLAB:textio:textio:InvalidStringProperty","FileType"));
        end

        if isThisAGoogleSheet && (~supplied.FileType || (supplied.FileType ...
                                                         && strcmpi(type, "spreadsheet")))
            ext = "";
            type = 'gsheet';

        elseif ~supplied.FileType || (ischar(type) && strcmp(type, "auto"))

            if isempty(ext)
                % Supply default extension
                ext = ".txt";
                inputFilename = inputFilename + ext;
            end

            switch lower(ext)
              case {'.txt' '.dat' '.csv'}
                type = 'text';
              case {'.xls' '.xlsx' '.xlsb' '.xlsm' '.xltx' '.xltm'}
                type = 'spreadsheet';
              case {'.xml'}
                type = 'xml';
              case {'.json'}
                type = 'json';
              otherwise
                error(message("MATLAB:table:write:UnrecognizedFileExtension",ext));
            end

        else

            fileTypes = {'text' 'spreadsheet' 'xml' 'json'};
            itype = find(strncmpi(type,fileTypes,strlength(type)));

            if isempty(itype)
                error(message("MATLAB:table:write:UnrecognizedFileType",type));
            elseif ~isscalar(itype)
                error(message("MATLAB:table:write:AmbiguousFileType",type));
            end

            type = fileTypes{itype};
            % Add default extension if necessary
            if isempty(ext)
                dfltFileExts = {'.txt' '.xls', '.xml' '.json'};
                ext = dfltFileExts{itype};
                inputFilename = [inputFilename ext];
            end
        end
    end
    try
        % check whether URL is valid
        validURL = matlab.io.internal.vfs.validators.isIRI(char(inputFilename));

        if validURL && type~="gsheet"
            % check whether scheme is http/s
            P = matlab.io.internal.filesystem.Path(inputFilename);
            if any(lower(P.Type) == ["http", "https"])
                error(message("MATLAB:virtualfileio:stream:writeNotAllowed"));
            end
        end

        if type == "text" || any(type == ["spreadsheet" "gsheet"])
            % Check WriteMode to determine whether the file should be
            % appended or overwritten
            pnames = {'WriteMode','WriteVariableNames','WriteRowNames'};

            if type == "text"
                dflts =  {'overwrite',true,false};
                validModes = ["overwrite","append"];
            else
                dflts = {'inplace',true,false};  % validation of WriteMode values
                validModes = ["inplace","overwritesheet","append","replacefile"];
            end

            [sharedArgs.WriteMode, sharedArgs.WriteVarNames, sharedArgs.WriteRowNames, ...
             supplied, remainingArgs]...
             = matlab.internal.datatypes.parseArgs(pnames, dflts, suppliedArgs{:});

            sharedArgs.WriteMode = validatestring(sharedArgs.WriteMode,validModes);
            sharedArgs.WriteRowNames = validateLogical(sharedArgs.WriteRowNames, ...
                                                       "WriteRowNames") && ~isempty(T.Properties.RowNames);
            sharedArgs.WriteVarNames = validateLogical(sharedArgs.WriteVarNames, ...
                                                       "WriteVariableNames");

            % Setup LocalToRemote object with a remote folder.
            % check if the file exists remotely, we need to download since we
            % will append to file
            if type == "spreadsheet" && any(sharedArgs.WriteMode == ...
                                            ["inplace", "append", "overwritesheet"])
                try
                    remote2Local = matlab.io.internal.vfs.stream.RemoteToLocal(inputFilename);
                    tempFile = remote2Local.LocalFileName;
                catch ME
                    if contains(ME.identifier,"EnvVariablesNotSet")
                        throwAsCaller(ME);
                    elseif any(ME.identifier == ["MATLAB:virtualfileio:stream:unableToOpenStream", ...
                                                 "MATLAB:virtualfilesystem:BadRegion"])
                        throwAsCaller(ME);
                    end
                    remote2Local = [];
                    tempFile = inputFilename;
                end
            end

            if validURL
                % remote write for spreadsheets
                if type == "spreadsheet"
                    fnWithoutPath = matlab.io.internal.vfs.validators.IRIFilename(inputFilename);
                    remoteFolder = extractBefore(inputFilename,fnWithoutPath);
                    ext = strfind(fnWithoutPath,".");
                    if ~isempty(ext)
                        index = ext(end)-1;
                        ext = extractAfter(fnWithoutPath,index);
                        fnWithoutPath = extractBefore(fnWithoutPath,index+1);
                    end
                    localToRemote = matlab.io.internal.vfs.stream.LocalToRemote(remoteFolder);
                    if ~isempty(remote2Local) && any(type == ["spreadsheet","text"])
                        % file exists in remote location, append to file
                        localToRemote.CurrentLocalFilePath = tempFile;
                        localToRemote.setRemoteFileName(fnWithoutPath, ext);
                    else
                        % file does not exist in remote location
                        localToRemote.setfilename(fnWithoutPath,ext);
                    end
                    localName = localToRemote.CurrentLocalFilePath;
                    validateRemotePath(localToRemote);
                else
                    % text files now have native cloud access support
                    localName = inputFilename;
                end
            elseif ~validURL && matlab.io.internal.vfs.validators.hasIriPrefix(inputFilename)
                % possibly something wrong with the URL such as a malformed Azure
                % URL missing the container@account part
                error(message("MATLAB:virtualfileio:stream:invalidFilename", inputFilename));

            elseif type ~= "gsheet"
                [path, ~, ext] = fileparts(inputFilename);
                if isempty(path)
                    % If no path is passed in, we should assume the current
                    % directory is the one we are using. Later on, some more general
                    % code will look for the existing file, but it does path lookup
                    % to match the file name.
                    localName = fullfile(pwd,inputFilename);
                else
                    % In the case of a full/partial path, no path lookup will
                    % happen.
                    localName = inputFilename;
                end
            end

            sharedArgs.SuppliedWriteVarNames = supplied.WriteVariableNames;

            switch lower(type)
              case "text"
                matlab.io.text.internal.write.writeTextFile(T,localName,sharedArgs,remainingArgs);
              case "spreadsheet"
                matlab.io.spreadsheet.internal.write.writeXLSFile(T,localName, extractAfter(ext,'.'), sharedArgs, remainingArgs{:});
              case "gsheet"
                googlesheetID = matlab.io.internal.common.validators.extractGoogleSheetIDFromURL(localName);
                matlab.io.internal.spreadsheet.assertGsheetExists(googlesheetID);

                indexForAutoFitWidth = 0;
                for ii = 1 : 2 : numel(remainingArgs)
                    if startsWith("UseExcel", remainingArgs(ii))
                        if remainingArgs{ii+1}
                            error(message("MATLAB:spreadsheet:gsheet:UseExcelNotAllowed"));
                        end
                    end
                    if startsWith("AutoFitWidth", remainingArgs(ii))
                        indexForAutoFitWidth = ii;
                    end
                end

                remainingArgs(end+(1:2)) = {"UseExcel", 2};

                if ~indexForAutoFitWidth
                    remainingArgs(end+(1:2)) = {"AutoFitWidth", false};
                end

                matlab.io.spreadsheet.internal.write.writeXLSFile(T, googlesheetID, "gsheet", sharedArgs, remainingArgs{:});
              otherwise
                error(message('MATLAB:table:write:UnrecognizedFileType',type));
            end

            if validURL && type == "spreadsheet"
                % upload the file to the remote location
                upload(localToRemote);
            end
        elseif type == "xml"
            % currently no shared args with text or spreadsheet files, VFS
            % support is implemented in c++
            matlab.io.xml.internal.write.writeTable(T,char(inputFilename),suppliedArgs);

        elseif type == "json"
            % currently no shared args with text or spreadsheet files, VFS
            % support is implemented in c++
            matlab.io.json.internal.write.writetable(T, inputFilename, suppliedArgs);
        end
    catch ME

        processError(inputFilename,ME);

        % if no other reason is caught above, check for the localToRemote
        % failed to write
        if exist("localToRemote","var")
            error(matlab.io.internal.vfs.util.convertStreamException(ME, remoteFolder));
        end

        throw(ME)
    end
end

function processError(inputFilename, ME)

    msgid = ME.identifier;
    pathObj = matlab.io.internal.filesystem.Path(inputFilename);

    if strcmp(msgid, "MATLAB:fileparts:MustBeChar")
        error(message("MATLAB:virtualfileio:path:cellWithEmptyStr","filename"));

    elseif matches(msgid, ["MATLAB:FileIO:InvalidRemoteLocation", ...
                           "MATLAB:FileIO:InvalidURLScheme", "MATLAB:virtualfileio:stream:unableToOpenStream"])
        error(message("MATLAB:virtualfileio:stream:CannotFindLocation", inputFilename, pathObj.Parent));

    elseif matches(msgid,["MATLAB:virtualfileio:stream:permissionDenied","MATLAB:virtualfileio:stream:fileNotFound"])
        % Provides a better error message if the reason the file was
        % not found due to invalid env variables.
        matlab.io.internal.vfs.validators.validateCloudEnvVariables(inputFilename);

    elseif strcmp(msgid, "MATLAB:FileIO:HadoopNotInitialized")

        ME = MException("MATLAB:virtualfileio:hadooploader:hadoopNotFound", ...
                        "Hadoop credentials not found.");
        error(matlab.io.internal.vfs.util.convertStreamException(ME, inputFilename));

    elseif strcmp(msgid, "MATLAB:badfid_mx")
        error(message("MATLAB:fopen:InvalidFileLocation"));

    elseif strcmp(msgid, "MATLAB:TooManyInputs")

        % TODO: Remove once writetable param parsing code is checked in
        error(message("MATLAB:table:parseArgs:BadParamName", ME.ArgumentName));

    elseif strcmp(msgid, "MATLAB:validation:IncompatibleSize")
        % TODO: Remove once writetable param parsing code is checked in
        error(message("MATLAB:table:InvalidLogicalVal", ME.ArgumentName));
    end
end

function assertNoBlankFileName(inputFilename,name,isThisAGoogleSheet)
    if ~isThisAGoogleSheet % Google sheets can end in a /
        if any(endsWith(inputFilename,[filesep,"/"])) ... "/" is folder for URL or Unix, or filesep on windows
                || strlength(name) == 0 % or literally nothing
            error(message("MATLAB:table:write:NoFilename"));
        end
    end
end
