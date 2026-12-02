{ pkgs, ... }:

let
  plugins = with pkgs.vimPlugins; [
    nerdtree
    nerdcommenter
    vim-surround
    vim-fugitive
    vim-tmux-navigator
    emmet-vim
    ultisnips
    vim-snippets
    ale
    vim-airline
    fzf-vim
    bclose-vim
    vim-javascript
    vim-jsx-pretty
    vimtex
    nvim-treesitter.withAllGrammars

    # Themes
    gruvbox
    tokyonight-nvim
    catppuccin-nvim
    kanagawa-nvim
  ];

  neovimPackage = pkgs.wrapNeovimUnstable pkgs.neovim-unwrapped {
    vimAlias = true;
    withPython3 = true;
    extraPython3Packages = ps: [ ps.pynvim ];
    inherit plugins;
    neovimRcContent = ''
      let g:mapleader = " "
      " This needs to go before plugins are loaded
      let g:ale_disable_lsp = 1

      let g:copilot_filetypes = {
            \			 'tex': v:false,
            \				'fountain': v:false,
            \			}

      "Fuzzy finding
      nnoremap <silent> <leader><Space> :Files<CR>
      nnoremap <silent> <leader>a :Buffers<CR>
      nnoremap <silent> <leader>g :Rg<CR>
      nnoremap <silent> <leader>l :Lines<CR>
      nnoremap <silent> <leader>L :BLines<CR>
      nnoremap <silent> <leader>A :Windows<CR>

      set nohlsearch

      "Quick Scope
      let g:qs_highlight_on_keys = ['f','F','t','T']

      " Indent
      set autoindent
      set smartindent

      augroup TreesitterSetup
        autocmd!
        autocmd VimEnter * lua local ok, ts = pcall(require, 'nvim-treesitter.configs'); if ok then ts.setup({ highlight = { enable = true }, indent = { enable = true } }) end
      augroup END

      "" Setup ale
      let g:ale_linters = {
      \     'javascript': ['eslint'],
      \     'typescript': ['eslint'],
      \			'python': ['flake8'],
      \}
      let g:ale_fixers = {
      \			'javascript': ['prettier', 'eslint'],
      \			'typescript': ['prettier', 'eslint'],
      \			'python': ['black'],
      \      '*': ['remove_trailing_lines', 'trim_whitespace'],
      \}

      let g:ale_sign_error = '❌'
      let g:ale_sign_warning = '⚠️'
      let g:ale_fix_on_save = 1

      " Deal with annoying escape delay
      set timeoutlen=1000 ttimeoutlen=0

      "Set tab to always be 4 spaces
      set tabstop=2
      set softtabstop=2
      set shiftwidth=2

      "Automatically run python script with f9
      autocmd FileType python map <buffer> <F9> :w<CR>:exec '!python3' shellescape(@%, 1)<CR>
      autocmd FileType python imap <buffer> <F9> <esc>:w<CR>:exec '!python3' shellescape(@%, 1)<CR>

      "Line numbering
      set nu

      "Vim splits
      nnoremap <C-J> <C-W><C-J>
      nnoremap <C-K> <C-W><C-K>
      nnoremap <C-L> <C-W><C-L>
      nnoremap <C-H> <C-W><C-H>
      set splitbelow
      set splitright

      " Keep completion menus opaque enough to separate them from the wallpaper.
      highlight Pmenu ctermbg=black guibg=#1a2238 guifg=#dce4f2

      augroup Smartf
        autocmd User SmartfEnter :hi Conceal ctermfg=204 guifg=#e49ae0
        autocmd User SmartfLeave :hi Conceal ctermfg=239 guifg=#46557a
      augroup end

      " Preserve Kanagawa's Japanese character while replacing its cool tones
      " and allowing Ghostty's dark, blurred wallpaper layer to show through.
      lua << EOF
      require('kanagawa').setup({
        transparent = true,
        dimInactive = false,
        colors = {
          palette = {
            sumiInk0 = '#080c18',
            sumiInk1 = '#0b101e',
            sumiInk2 = '#0e1424',
            sumiInk3 = '#131a2e',
            sumiInk4 = '#1a2238',
            sumiInk5 = '#2b3654',
            sumiInk6 = '#46557a',
            waveBlue1 = '#1a2238',
            waveBlue2 = '#24304f',
            winterBlue = '#172036',
            autumnRed = '#7cb8ff',
            autumnGreen = '#8fe0b8',
            autumnYellow = '#f2d48a',
            samuraiRed = '#f2708a',
            roninYellow = '#f2d48a',
            waveAqua1 = '#8fe0b8',
            dragonBlue = '#7fe0e0',
            oldWhite = '#cad4e8',
            fujiWhite = '#dce4f2',
            fujiGray = '#6f80a6',
            oniViolet = '#7cb8ff',
            oniViolet2 = '#e49ae0',
            crystalBlue = '#e49ae0',
            springViolet1 = '#e49ae0',
            springViolet2 = '#7fe0e0',
            springBlue = '#7cb8ff',
            lightBlue = '#eaf0fa',
            waveAqua2 = '#9fd8f0',
            springGreen = '#8fe0b8',
            boatYellow1 = '#a990d8',
            boatYellow2 = '#f2d48a',
            carpYellow = '#f7e0a8',
            sakuraPink = '#e49ae0',
            waveRed = '#7cb8ff',
            peachRed = '#f2708a',
            surimiOrange = '#f4a07a',
            katanaGray = '#93a3c6',
          },
        },
      })
      EOF

      set background=dark
      colorscheme kanagawa
    '';
  };
in
{
  # Keep Stylix from overriding the manually configured Neovim theme.
  stylix.targets.neovim.enable = false;

  home.packages = [ neovimPackage ];
}
