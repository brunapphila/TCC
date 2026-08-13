% =========================================================================
% TCC - Análise Espectral Lote (PSD Welch 5s) - Dados e Imagens Individuais
% Autor: Bruna (Engenharia Biomédica - UNIFESP)
% Descrição: Processa arquivos .set de uma pasta e salva, para cada arquivo:
%            1) Um arquivo .mat contendo as matrizes e vetores de PSD.
%            2) Um arquivo .png com o gráfico das curvas de PSD (300 DPI).
% =========================================================================

clear; clc; close all;

% 1. Inicialização do EEGLAB em modo silencioso
if ~exist('eeglab', 'file')
    error('O EEGLAB não está no path do MATLAB. Adicione a pasta do EEGLAB primeiro.');
end
[ALLEEG, EEG, CURRENTSET, ALLCOM] = eeglab;

% 2. Seleção dos Diretórios (Origem e Destino)
data_dir = uigetdir('', 'Selecione a pasta onde estão os arquivos .set');
if data_dir == 0, return; end

output_dir = uigetdir(data_dir, 'Selecione a pasta onde serão SALVOS os arquivos (.mat e .png)');
if output_dir == 0, return; end

% Lista todos os arquivos .set
file_list = dir(fullfile(data_dir, '*.set'));
num_files = length(file_list);

if num_files == 0
    error('Nenhum arquivo .set foi encontrado em: %s', data_dir);
end

fprintf('Encontrados %d arquivos .set. Iniciando processamento individual...\n\n', num_files);

% 3. Parâmetros da Análise Espectral (PSD via Welch)
win_sec = 5; % Janela temporal de 5 segundos

% 4. Loop de Processamento, Plotagem e Salvamento Individual
for k = 1:num_files
    file_name = file_list(k).name;
    [~, name_no_ext, ~] = fileparts(file_name);
    
    fprintf('[%d/%d] Processando: %s...\n', k, num_files, file_name);
    
    % Carrega o conjunto de dados no EEGLAB
    EEG = pop_loadset('filename', file_name, 'filepath', data_dir);
    EEG = eeg_checkset(EEG);
    
    % Parâmetros de amostragem e janelamento
    fs = EEG.srate;
    win_samples = round(win_sec * fs);
    overlap = round(win_samples * 0.5); % 50% de sobreposição
    nfft = win_samples;                % Resolução espectral Δf = 0.2 Hz
    
    channel_data = EEG.data;
    [n_channels, ~] = size(channel_data);
    
    % Rótulos dos canais
    if isfield(EEG, 'chanlocs') && ~isempty(EEG.chanlocs)
        chan_labels = {EEG.chanlocs.labels};
    else
        chan_labels = arrayfun(@(x) sprintf('Ch%d', x), 1:n_channels, 'UniformOutput', false);
    end
    
    % Calcula PSD de Welch para o primeiro canal
    [psd_first, freqs] = pwelch(channel_data(1, :), win_samples, overlap, nfft, fs);
    num_freqs = length(freqs);
    
    % Matriz para armazenar PSD de todos os canais (Canais x Frequências)
    file_psd = zeros(n_channels, num_freqs);
    file_psd(1, :) = psd_first;
    
    % Loop para os demais canais
    for ch = 2:n_channels
        file_psd(ch, :) = pwelch(channel_data(ch, :), win_samples, overlap, nfft, fs);
    end
    
    % Converte a matriz inteira para escala logarítmica (dB/Hz)
    file_psd_db = 10 * log10(file_psd);
    
    % Média espacial dos canais (linear e em dB)
    mean_psd_linear = mean(file_psd, 1);
    mean_psd_db = 10 * log10(mean_psd_linear);
    
    % ---------------------------------------------------------------------
    % 5. PLOTAGEM DO GRÁFICO INDIVIDUAL (Em modo oculto para ganho de velocidade)
    % ---------------------------------------------------------------------
    fig = figure('Visible', 'off', 'Color', [1 1 1], 'Position', [100, 100, 900, 500]);
    plot(freqs, file_psd_db', 'LineWidth', 1.0);
    hold on;
    % Adiciona a curva da média global tracejada em destaque
    plot(freqs, mean_psd_db, 'k--', 'LineWidth', 2.0);
    hold off;
    
    grid on;
    xlabel('Frequência (Hz)', 'FontSize', 11, 'FontWeight', 'bold');
    ylabel('Densidade Espectral de Potência (dB/Hz)', 'FontSize', 11, 'FontWeight', 'bold');
    title(sprintf('PSD de Welch - %s (Janela: %ds | Resolução: 0.2 Hz)', ...
          strrep(name_no_ext, '_', '\_'), win_sec), 'FontSize', 12, 'FontWeight', 'bold');
    xlim([1 45]);
    
    if n_channels <= 32
        legend([chan_labels, {'Média Global'}], 'Location', 'northeastoutside', 'FontSize', 8);
    end

    % ---------------------------------------------------------------------
    % 6. SALVAMENTO DOS ARQUIVOS (.MAT E .PNG)
    % ---------------------------------------------------------------------
    % A) Salva o arquivo numérico .mat individual
    output_mat_name = sprintf('%s_psd.mat', name_no_ext);
    individual_mat_path = fullfile(output_dir, output_mat_name);
    
    save(individual_mat_path, ...
         'file_psd', 'file_psd_db', 'mean_psd_linear', 'mean_psd_db', ...
         'freqs', 'fs', 'chan_labels', 'win_sec');
     
    % B) Salva a imagem .png do gráfico individual (300 DPI)
    output_img_name = sprintf('%s_psd.png', name_no_ext);
    individual_img_path = fullfile(output_dir, output_img_name);
    
    exportgraphics(fig, individual_img_path, 'Resolution', 300);
    close(fig); % Libera a figura da memória do MATLAB
    
    fprintf('   -> Salvo com sucesso: "%s" e "%s"\n\n', output_mat_name, output_img_name);
end

disp('=================================================================');
disp('Processamento concluído! Todos os arquivos .mat e .png foram gerados.');
disp('=================================================================');
