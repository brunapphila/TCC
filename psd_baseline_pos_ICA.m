% =========================================================================
% TCC - Análise Espectral (PSD Welch - Janela 5s) em Lote (.set/.fdt)
% Autor: Bruna
% Descrição: Processa arquivos .set de uma pasta, plota a PSD de todos e 
%            salva os resultados (.mat) e o gráfico (.png) no disco.
% =========================================================================

clear; clc; close all;

% 1. Inicialização do EEGLAB (modo silencioso)
if ~exist('eeglab', 'file')
    error('O EEGLAB não está no path do MATLAB. Adicione a pasta do EEGLAB primeiro.');
end
[ALLEEG, EEG, CURRENTSET, ALLCOM] = eeglab;

% 2. Seleção dos Diretórios (Origem e Destino)
data_dir = uigetdir('', 'Selecione a pasta onde estão os arquivos .set');
if data_dir == 0, return; end

output_dir = uigetdir(data_dir, 'Selecione (ou crie) a pasta para SALVAR os resultados');
if output_dir == 0, return; end

% Lista todos os arquivos .set no diretório selecionado
file_list = dir(fullfile(data_dir, '*.set'));
num_files = length(file_list);

if num_files == 0
    error('Nenhum arquivo .set foi encontrado em: %s', data_dir);
end

fprintf('Encontrados %d arquivos .set para processamento.\n', num_files);

% 3. Parâmetros da Análise Espectral (PSD via Welch)
win_sec = 5; 

% Estruturas para acúmulo de dados
group_psd = {};    
group_freqs = {};  
file_names = {};   

% 4. Loop de Processamento
for k = 1:num_files
    file_name = file_list(k).name;
    fprintf('[%d/%d] Processando: %s...\n', k, num_files, file_name);
    
    % Carrega o conjunto de dados no EEGLAB
    EEG = pop_loadset('filename', file_name, 'filepath', data_dir);
    EEG = eeg_checkset(EEG);
    
    % Extrai parâmetros de amostragem
    fs = EEG.srate;
    win_samples = round(win_sec * fs);
    overlap = round(win_samples * 0.5); % 50% de sobreposição
    nfft = win_samples;                % Δf = 0.2 Hz
    
    channel_data = EEG.data;
    [n_channels, ~] = size(channel_data);
    
    % PSD para o primeiro canal
    [psd_temp, freqs] = pwelch(channel_data(1, :), win_samples, overlap, nfft, fs);
    file_psd = zeros(n_channels, length(freqs));
    file_psd(1, :) = psd_temp;
    
    % PSD para os demais canais
    for ch = 2:n_channels
        file_psd(ch, :) = pwelch(channel_data(ch, :), win_samples, overlap, nfft, fs);
    end
    
    % Média espacial de todos os canais do registro
    mean_subject_psd = mean(file_psd, 1);
    
    group_psd{end+1} = mean_subject_psd;
    group_freqs{end+1} = freqs;
    
    [~, name_no_ext, ~] = fileparts(file_name);
    file_names{end+1} = strrep(name_no_ext, '_', '\_');
end

% 5. Plotagem Unificada
fig = figure('Color', [1 1 1], 'Position', [100, 100, 1000, 600]);
hold on;

colors = lines(num_files);
for k = 1:num_files
    psd_db = 10 * log10(group_psd{k});
    freqs = group_freqs{k};
    plot(freqs, psd_db, 'LineWidth', 1.5, 'Color', colors(k, :));
end

hold off; grid on;
xlabel('Frequência (Hz)', 'FontSize', 12, 'FontWeight', 'bold');
ylabel('Densidade Espectral de Potência (dB/Hz)', 'FontSize', 12, 'FontWeight', 'bold');
title(sprintf('PSD de Welch Global por Registro (Janela: %ds | Resolução: %.1f Hz)', win_sec, 1/win_sec), ...
      'FontSize', 13, 'FontWeight', 'bold');
xlim([1 45]); 

if num_files <= 25
    legend(file_names, 'Location', 'northeastoutside', 'Interpreter', 'tex');
end

% =========================================================================
% 6. SALVAMENTO DOS ARQUIVOS EM DISCO (EXPORTAÇÃO)
% =========================================================================

% A) Salva a imagem do gráfico em alta resolução (300 DPI)
image_path = fullfile(output_dir, 'Grafico_PSD_Welch_Unificado.png');
exportgraphics(fig, image_path, 'Resolution', 300);
fprintf('\n[SUCESSO] Gráfico salvo em: %s\n', image_path);

% B) Salva as matrizes de dados em um arquivo .mat estruturado
mat_path = fullfile(output_dir, 'Resultados_PSD_Welch.mat');
save(mat_path, 'group_psd', 'group_freqs', 'file_names', 'win_sec');
fprintf('[SUCESSO] Dados numéricos da PSD salvos em: %s\n\n', mat_path);