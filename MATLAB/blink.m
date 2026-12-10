clear;
close all;

% --- Step 1: Setup Webcam ---
cam = webcam;
disp('Starting camera... Press Ctrl+C to stop');

% --- Step 2: Create Detectors ---
faceDetector = vision.CascadeObjectDetector();
eyeDetector  = vision.CascadeObjectDetector('EyePairBig');

% --- Step 3: Morse Dictionary ---
morseMap = containers.Map( ...
    {'.-', '-...', '-.-.', '-..', '.', '..-.', '--.', '....', '..', ...
    '.---', '-.-', '.-..', '--', '-.', '---', '.--.', '--.-', '.-.', ...
    '...', '-', '..-', '...-', '.--', '-..-', '-.--', '--..'}, ...
    {'A','B','C','D','E','F','G','H','I','J','K','L','M','N','O','P','Q','R','S','T','U','V','W','X','Y','Z'});

% --- Step 4: Initialize Parameters ---
blinkThreshold = 0.2;   % EAR threshold
dotTime = 0.4;          % ≤0.4s = dot, >0.4s = dash
morseChar = '';         % store dot/dash sequence
textOutput = '';        % final decoded text
blinkStart = 0;
blinkDetected = false;

figure('Name','Eye Blink Morse Communication','NumberTitle','off');

% --- Step 5: Main Loop ---
while true
    frame = snapshot(cam);
    frameGray = rgb2gray(frame);

    % Detect face
    bboxesFace = step(faceDetector, frameGray);
    if ~isempty(bboxesFace)
        faceROI = imcrop(frameGray, bboxesFace(1,:));
        bboxesEyes = step(eyeDetector, faceROI);

        if ~isempty(bboxesEyes)
            % Draw boxes
            frame = insertObjectAnnotation(frame,'rectangle',bboxesFace(1,:),'Face');
            for i = 1:size(bboxesEyes,1)
                frame = insertObjectAnnotation(frame,'rectangle',bboxesEyes(i,:),'Eyes');
            end

            % --- Simulated Blink Logic (Replace with EAR for real system) ---
            % Compute intensity of eye region (as a simple proxy)
            eyeRegion = imcrop(faceROI, bboxesEyes(1,:));
            avgIntensity = mean(eyeRegion(:)) / 255;

            % When eyes close → intensity decreases
            if avgIntensity < 0.35 && ~blinkDetected
                blinkDetected = true;
                blinkStart = tic;
            elseif avgIntensity >= 0.35 && blinkDetected
                blinkDuration = toc(blinkStart);
                blinkDetected = false;

                % Categorize blink
                if blinkDuration <= dotTime
                    morseChar = [morseChar '.'];
                    sound(sin(1:200)); % short beep
                else
                    morseChar = [morseChar '-'];
                    sound(sin(1:400)); % long beep
                end

                fprintf('Morse so far: %s\n', morseChar);
            end
        end
    end

    % --- Display Frame ---
    imshow(frame);
    title(['Morse: ' morseChar ' | Text: ' textOutput]);

    % --- Keyboard Controls ---
    % Press SPACE = confirm letter
    % Press ENTER = display full word
    % Press BACKSPACE = clear
    % Press ESC = quit
    key = get(gcf,'CurrentCharacter');
    if ~isempty(key)
        switch key
            case ' ' % Confirm letter
                if isKey(morseMap, morseChar)
                    letter = morseMap(morseChar);
                else
                    letter = '?';
                end
                textOutput = [textOutput letter];
                morseChar = '';
                disp(['Decoded Text: ' textOutput]);

            case char(13) % ENTER key
                disp(['Final Word: ' textOutput]);
                morseChar = '';
                textOutput = '';

            case char(8) % BACKSPACE key
                morseChar = '';

            case char(27) % ESC key
                break;
        end
        set(gcf,'CurrentCharacter',char(1)); % reset key
    end
end

clear cam;
disp('Session Ended');
