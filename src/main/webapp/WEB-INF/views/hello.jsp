<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" %>
<!DOCTYPE html>
<html lang="ja">
<head><meta charset="UTF-8"><title>Krazo on Tomcat</title></head>
<body>
<h1 id="greeting">Hello, ${mvc.encoders.html(name)}!</h1>
<p id="server">${mvc.encoders.html(serverInfo)}</p>
<p><a href="${mvc.uri('TaskController#list')}">tasks</a></p>
</body>
</html>
