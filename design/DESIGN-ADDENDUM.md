# Adendo de design (SPEC v1.1 — sem jailbreak)

Atualização sobre o DESIGN.md (escrito antes da correção de arquitetura):

1. **Compatibilidade**: a aba Conta mostra a MATRIZ 17–27 (kernel 17.0–18.7.1 ·
   bad_query 26.0–26.6.1 · worse_query 26.7–27.2.1 · 27.3b1 experimental).
2. **Ativação de acesso**: no iOS 17/18 (kernel), a aba Início exibe o botão
   "Ativar Acesso" na barra de navegação; status via alerta padrão Apple.
   Nos demais iOS a ativação é automática sob demanda.
3. **App Group**: se faltar (iOS 26.7+/27), a ação mostra o erro
   APP_GROUP_MISSING com instrução de reassinar.
4. Resto do design (dark, #0B0D12/#151923/#7C5CFF, SF Symbols, UISwitch,
   UIAlertController) permanece conforme DESIGN.md e mockup-telas.svg.
