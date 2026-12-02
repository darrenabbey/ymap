function [largestchrom, full_data_threshold, SNPs_count, SNPs_to_fullData_ratio, phased_plot, phased_plot2, unphased_plot, unphased_plot2] = calculate_SNP_bin_intensities(genomeDir, chrom_width, bases_per_bin_SNP, chrom_in_use, chroms, per_chrom_SNPindex, bin_start, bin_end, chrom_SNPdata)
% CALCULATE_SNP_BIN_INTENSITIES Calculates SNP counts and width-scaled color saturation ratios per bin.

fprintf('\t|\tCalculate color intensity for each chromosome bin.\n');
largestchrom = find(chrom_width == max(chrom_width));
largestchrom = largestchrom(1);

% Threshold set for good figures with Candida albicans. Other species with less SNPs may not be ideal.
%	full_data_threshold = 45;      %floor(bases_per_bin_SNP/100);  % C. albicans, highly heterozygous.
%	full_data_threshold = 4;       %floor(bases_per_bin_SNP/1000); % C. parapsilosis, far less heterozygous.
if (exist([genomeDir 'threshold.SNPs.txt'], 'file') == 0)
	% default if no threshold.SNPs.txt file is found; works well for Candida albicans or genomes with large numbers of SNPs.
	full_data_threshold = 45;
else
	full_data_threshold = str2num(fileread([genomeDir 'threshold.SNPs.txt']));
end;

% Reference bin width (in bp) that full_data_threshold was calibrated for.
standard_bin_width = bases_per_bin_SNP;

num_chroms             = length(chrom_in_use);
SNPs_count             = cell(1, num_chroms);
SNPs_to_fullData_ratio = cell(1, num_chroms);
phased_plot            = cell(1, num_chroms);
phased_plot2           = cell(1, num_chroms);
unphased_plot          = cell(1, num_chroms);
unphased_plot2         = cell(1, num_chroms);

for chrom = 1:num_chroms
	if (chrom_in_use(chrom) == 1)
		SNPbin_mask    = (chroms == chrom);
		SNPbin_indices = find(SNPbin_mask);

		for line_idx = SNPbin_indices(:)'
			idx = per_chrom_SNPindex(line_idx);

			% Scale threshold proportionally to variable bin width (with a floor of 1 SNP).
			bin_width     = max(1, bin_end(line_idx) - bin_start(line_idx) + 1);
			bin_threshold = max(1, full_data_threshold * (bin_width / standard_bin_width));

			% Total heterozygous data points in this bin.
			%	divide by the threshold for full color saturation in SNP/LOH figure.
			%	any bins with more data than the threshold for full color saturation are limited to full saturation.
			SNPs_count{chrom}(idx)             = length(chrom_SNPdata{chrom,1}{idx}) + length(chrom_SNPdata{chrom,2}{idx});
			SNPs_to_fullData_ratio{chrom}(idx) = min(1, SNPs_count{chrom}(idx) / bin_threshold);

			% Phased data points and saturation ratio.
			phased_plot{chrom}(idx)            = length(chrom_SNPdata{chrom,1}{idx});
			phased_plot2{chrom}(idx)           = min(1, phased_plot{chrom}(idx) / bin_threshold);

			% Unphased data points and saturation ratio.
			unphased_plot{chrom}(idx)          = length(chrom_SNPdata{chrom,2}{idx});
			unphased_plot2{chrom}(idx)         = min(1, unphased_plot{chrom}(idx) / bin_threshold);
		end;
	end;
end;
fprintf('\n');
end
