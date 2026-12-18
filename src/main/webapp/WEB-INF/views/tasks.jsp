<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" %>
<%@ taglib prefix="c" uri="jakarta.tags.core" %>
<!DOCTYPE html>
<html lang="ja">
<head><meta charset="UTF-8"><title>Tasks</title></head>
<body>
<h1>Tasks</h1>
<c:if test="${not empty flash.text}"><p id="flash"><c:out value="${flash.text}"/></p></c:if>
<c:forEach var="e" items="${errors}"><p class="error"><c:out value="${e}"/></p></c:forEach>
<form action="${mvc.uri('TaskController#create')}" method="post" accept-charset="UTF-8">
    <input type="hidden" name="${mvc.csrf.name}" value="${mvc.csrf.token}"/>
    <input type="text" name="title"/>
    <button type="submit">add</button>
</form>
<ul>
    <c:forEach var="t" items="${tasks}"><li><c:out value="${t}"/></li></c:forEach>
</ul>
</body>
</html>
