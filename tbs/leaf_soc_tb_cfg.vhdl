configuration leaf_soc_tb_sim of leaf_soc_tb is
    for tb
        for uut : leaf_soc
            use entity work.leaf_soc(rtl);
            for rtl
                for ram1_macro_gen
                    for soc_ram1 : wb_ram_dp_macro
                        use entity work.wb_ram_dp_macro(rtl);
                        for rtl
                            for macros
                                for all : sram_dp
                                    use entity work.sram_dp(sim);
                                end for;
                            end for;
                        end for;
                    end for;
                end for;
            end for;
        end for;
    end for;
end configuration leaf_soc_tb_sim;
