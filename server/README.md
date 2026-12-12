# Painel External iOS

Requer Python 3.11 ou posterior. No PowerShell, dentro desta pasta:

```powershell
$env:EXTERNAL_IOS_ADMIN_TOKEN = python -c "import secrets; print(secrets.token_urlsafe(32))"
python server.py --data ./data
```

Abra http://127.0.0.1:8765 no navegador. A chave está na variável de ambiente da sessão que iniciou o serviço. Guarde-a no gerenciador de senhas e configure o mesmo valor nos próximos inícios. O painel solicita a chave a cada nova página. O catálogo e os downloads são públicos.

Escolha o jogo, a versão e a função. O nome do arquivo enviado será o nome que o app procurará na pasta selecionada. Uma nova publicação na mesma combinação atualiza a referência do catálogo. Os downloads anteriores permanecem disponíveis pelo hash. Cada arquivo aceita até 64 MiB. Faça backup conjunto de `catalog.sqlite3` e `blobs/` com o serviço parado.

Para acesso pelo iPhone, publique atrás de um proxy HTTPS com certificado confiável. Encaminhe o domínio inteiro, inclusive `/api/` e `/files/`, para o servidor. Configure o proxy para aceitar uploads de até 64 MiB. Defina a origem HTTPS em `app/BuildConfig.h`, na constante `EXCatalogBaseURL`, antes de compilar o app. Por padrão o serviço escuta apenas no loopback. Consulte `python server.py --help` para alterar porta, endereço ou diretório de dados.
