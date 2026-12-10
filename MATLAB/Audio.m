clear;
close all;
% --- Step 1: Setup Webcam ---
% *** ADJUST THIS LINE FOR YOUR WEBCAM (e.g., 'Webcam C920') ***
cam = webcam('HP Wide Vision HD Camera', 'Resolution', '640x480'); 
disp('Starting camera... Press Ctrl+C to stop');
disp('---------------------------------------------------------');
disp('🗣️ Audio Output Status:');
disp('   - Using robust VBScript method for loud Windows TTS.');
disp('   - Dot Time: 5.0s | Dah Time: 6.0s');
disp('---------------------------------------------------------');
% --- Step 2: Create Detectors ---
faceDetector = vision.CascadeObjectDetector();
eyeDetector  = vision.CascadeObjectDetector('EyePairBig'); 
% --- Step 3: Morse Dictionary (FULLY CORRECTED) ---
morseMap = containers.Map( ...
    {'.-', '-...', '-.-.', '-..', '.', '..-.', '--.', '....', '..', ...
    '.---', '-.-', '.-..', '--', '-.', '---', '.--.', '--.-', '.-.', ...
    '...', '-', '..-', '...-', '.--', '-..-', '-.--', '--..'}, ...
    {'A','B','C','D','E','F','G','H','I','J','K','L','M','N','O','P','Q','R','S','T','U','V','W','X','Y','Z'});
% --- Step 4: Initialize Parameters and Function Handle ---
% *** ADJUSTED TIMINGS BASED ON USER REQUEST ***
dotTime = 5.0;               % Max duration for a DOT blink (5 seconds)
dashTimeThreshold = 6.0;     % Min duration for a DASH blink (6 seconds)
% Increased separation between thresholds ensures clean symbol breaks
closedEyeThreshold = 0.40;   % Lower threshold to ensure "closed" state is registered
openEyeThreshold = 0.55;     % Higher threshold to guarantee a clean "open" reset between long blinks
morseChar = '';         
textOutput = '';        
blinkStart = 0;         
blinkDetected = false;  
figure('Name','Eye Blink Morse Communication','NumberTitle','off', 'Position', [100 100 700 600]);
% --- Function Handle Definition ---
speakFunction = @(textToSpeak) runSpeech(textToSpeak);
% --- Step 5: Main Loop ---
while true
    frame = snapshot(cam);
    frameGray = rgb2gray(frame);
    bboxesFace = step(faceDetector, frameGray);
    
    if ~isempty(bboxesFace)
        faceROI = imcrop(frameGray, bboxesFace(1,:)); 
        bboxesEyes = step(eyeDetector, faceROI);
        
        if ~isempty(bboxesEyes)
            frame = insertObjectAnnotation(frame,'rectangle',bboxesFace(1,:),'Face');
            eyeBboxOnFrame = bboxesEyes(1,:);
            eyeBboxOnFrame(1:2) = eyeBboxOnFrame(1:2) + bboxesFace(1,1:2) - 1;
            frame = insertObjectAnnotation(frame,'rectangle',eyeBboxOnFrame,'Eyes (Pair)');
            
            eyeRegion = imcrop(faceROI, bboxesEyes(1,:));
            refinedBBox = [1, 1, size(eyeRegion, 2), round(size(eyeRegion, 1) * 0.60)];
            refinedEyeROI = imcrop(eyeRegion, refinedBBox);
            
            avgIntensity = mean(refinedEyeROI(:)) / 255; 
            frame = insertText(frame, [10, size(frame,1)-30], sprintf('Intensity: %.2f', avgIntensity), 'FontSize', 14, 'BoxOpacity', 0.8);
            % Blink Logic
            % START Blink Timer 
            if avgIntensity < closedEyeThreshold && ~blinkDetected
                blinkDetected = true;
                blinkStart = tic; 
                
            % END Blink Timer 
            elseif avgIntensity >= openEyeThreshold && blinkDetected 
                blinkDuration = toc(blinkStart);
                blinkDetected = false;
                
                Fs = 8192; 
                click_duration_s = 0.05; 
                t = 0:1/Fs:click_duration_s;
                detected_symbol = '';
                
                % Categorization based on user-defined times
                if blinkDuration <= dotTime 
                    detected_symbol = '.';
                    morseChar = [morseChar detected_symbol]; 
                    
                    click_tone = sin(2*pi*1000*t);
                    sound(click_tone, Fs); 
                    
                elseif blinkDuration > dashTimeThreshold
                    detected_symbol = '-';
                    morseChar = [morseChar detected_symbol];
                    
                    dash_tone = sin(2*pi*500*t); 
                    sound(dash_tone, Fs);
                    
                else
                    detected_symbol = 'IGNORED (Time between 2s and 3s)';
                end
                
                fprintf('DETECTED: %s | Duration: %.2fs | Morse so far: %s\n', detected_symbol, blinkDuration, morseChar);
            end 
        end
    end
    
    % --- Display Frame ---
    imshow(frame);
    title(['Morse: ' morseChar ' | Text: ' textOutput ' | Thresholds: ' num2str(closedEyeThreshold) '/' num2str(openEyeThreshold)]); 
    pause(0.01);
    
    % --- Keyboard Controls ---
    key = get(gcf,'CurrentCharacter');
    if ~isempty(key)
        switch key
            case ' ' % SPACE = Confirm letter and SPEAK the letter
                cleanMorse = strtrim(morseChar); 
                
                if isKey(morseMap, cleanMorse)
                    letter = morseMap(cleanMorse);
                else
                    letter = '?';
                end
                
                textOutput = [textOutput letter]; 
                morseChar = ''; 
                
                disp(['Decoded Letter: ' letter ' | Full Text: ' textOutput]); 
                
                % --- AUDIO LOGIC FOR THE LETTER ---
                if ~strcmp(letter, '?') 
                    speakFunction(lower(letter)); % Speak the letter
                end
            case char(13) % ENTER key = INSERT SPACE and SPEAK the entire sentence (MODIFIED LOGIC)
                
                % --- MODIFIED: Prepare the full sentence to speak ---
                sentenceToSpeak = strtrim(textOutput);
                
                % --- AUDIO LOGIC FOR THE SENTENCE ---
                if ~isempty(sentenceToSpeak)
                    disp(['🗣️ Speaking sentence: ' sentenceToSpeak]);
                    speakFunction(lower(sentenceToSpeak)); % Speak the full sentence
                end
                
                textOutput = [textOutput ' '];
                disp(['Added Space | Full Text: ' textOutput]);
                morseChar = ''; 
                
            case char(10) % Ctrl+J (Line Feed) = FINAL WORD RESET 
                disp('---------------------------');
                disp(['FINAL WORD: ' textOutput]);
                disp('---------------------------');
                morseChar = ''; 
                textOutput = ''; 
                
            case char(8) % BACKSPACE key = Clear current Morse sequence
                morseChar = ''; 
                disp('Current Morse cleared.');
                
            case char(27) % ESC key = Quit
                break;
        end
        set(gcf,'CurrentCharacter',char(1));
    end
end
% --- Cleanup ---
clear cam;
close all;
disp('Session Ended');
% =======================================================================
% --- LOCAL FUNCTION DEFINITIONS (MUST APPEAR AT THE END OF THE FILE) ---
% =======================================================================
function runSpeech(textToSpeak)
    % This function uses the robust VBScript method for Windows TTS (Text-to-Speech)
    try
        % 1. Try to use the built-in MATLAB 'speech' function
        speech(textToSpeak);
    catch
        % 2. If 'speech' fails, use OS-level commands
        
        if ispc % Windows (using robust VBScript method)
            tempFileName = 'speak_temp.vbs';
            
            % VBScript content using SAPI.spvoice
            vbsContent = sprintf(...
                ['Set Sapi = CreateObject("sapi.spvoice")\n',...
                 'Sapi.Volume = 100\n',... % <-- SETS VOLUME TO MAXIMUM (100)
                 'Sapi.Speak "%s"'], textToSpeak);
            
            fid = fopen(tempFileName, 'w');
            if fid ~= -1
                fprintf(fid, '%s', vbsContent);
                fclose(fid);
                
                % Execute the VBScript using Windows Command Prompt (cscript)
                status = system(sprintf('cscript //Nologo %s', tempFileName));
                
                % Clean up the temporary file
                delete(tempFileName);
                
                if status ~= 0
                    fprintf(2, '\nERROR: Windows TTS failed (Status: %d). Check your system audio.\n', status);
                end
            else
                fprintf(2, '\nERROR: Could not create temporary VBScript file for speaking.\n');
            end
            
        elseif ismac % macOS (Placeholder)
            system(sprintf('say -r 250 -v Alex %s', textToSpeak));
            
        else
            % For Linux/Other systems
            fprintf('\nSystem TTS not supported. Install a TTS tool or check the documentation.\n');
        end
    end
end