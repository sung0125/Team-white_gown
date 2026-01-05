<%@ page contentType="text/html;charset=UTF-8" language="java" %>

<%!
    // HTML 본문 출력용 이스케이프 (XSS 방지)
    public static String escHtml(String s) {
        if (s == null) return "";
        return s.replace("&", "&amp;")
                .replace("<", "&lt;")
                .replace(">", "&gt;")
                .replace("\"", "&quot;")
                .replace("'", "&#x27;");
    }

    // HTML attribute(value="", id="", href="")용 이스케이프
    public static String escAttr(String s) {
        return escHtml(s);
    }

    // JS 문자열 컨텍스트용 이스케이프 (onclick 인자 등)
    public static String escJs(String s) {
        if (s == null) return "";
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '\\': sb.append("\\\\"); break;
                case '\'': sb.append("\\'"); break;
                case '\"': sb.append("\\\""); break;
                case '\r': sb.append("\\r"); break;
                case '\n': sb.append("\\n"); break;
                case '\t': sb.append("\\t"); break;
                case '\b': sb.append("\\b"); break;
                case '\f': sb.append("\\f"); break;
                case '<':  sb.append("\\x3C"); break; // </script> 우회 방지
                case '>':  sb.append("\\x3E"); break;
                case '&':  sb.append("\\x26"); break;
                default:
                    // 제어문자 방지
                    if (c < 0x20) sb.append(String.format("\\u%04x", (int)c));
                    else sb.append(c);
            }
        }
        return sb.toString();
    }
%>

<%@ page import="java.util.*" %>
<%
    String cp = request.getContextPath();

    Object authCheck = session.getAttribute("sks_current_user");
    if (authCheck == null) {
%>
        <script>
            alert("예약 조회는 로그인 후 가능합니다.");
            location.href = "<%= escAttr(cp) %>/login/login.jsp";
        </script>
<%
        return;
    }

    // 세션에서 로그인 정보 가져오기
    Object userObj = session.getAttribute("sks_current_user");
    String sessionName = null;
    boolean isLoggedIn = false;

    if (userObj != null && userObj instanceof Map) {
        Map<String, Object> userMap = (Map<String, Object>) userObj;
        sessionName = String.valueOf(userMap.get("name"));
        if (sessionName != null && !sessionName.equals("null")) {
            isLoggedIn = true;
        }
    }

    // 백엔드로부터 전달받은 조회 결과 확인
    List<Map<String, String>> searchResults = (List<Map<String, String>>) request.getAttribute("searchResults");
    boolean hasResults = (searchResults != null && !searchResults.isEmpty());

    boolean searched = (request.getAttribute("searched") != null);

    // 서버에서 message를 내려주는 경우가 있으면 표시(선택)
    String message = (String) request.getAttribute("message");
    boolean hasMessage = (message != null && !message.trim().isEmpty());
%>

<!DOCTYPE html>
<html lang="ko">
<head>
    <meta charset="UTF-8">
    <title>SKS 병원 - 진료예약 조회</title>
    <style>
        * { box-sizing: border-box; }
        body { font-family: 'Malgun Gothic', sans-serif; background-color: #f0f2f5; margin:0; padding:20px; }
        .container { max-width: 700px; margin: 30px auto; background: #fff; padding: 40px 30px; border-radius: 15px; box-shadow: 0 4px 8px rgba(0,0,0,0.1); }
        h1, h2 { text-align: center; color: #333; }
        h2 { font-size: 20px; margin-top: 40px; border-bottom: 2px solid #007bff; padding-bottom: 10px; display: inline-block; width: 100%; text-align: left;}

        label { display: block; margin-top: 20px; font-weight: bold; }
        input, button { width: 100%; padding: 12px; margin-top: 8px; border-radius: 8px; border: 1px solid #ccc; font-size: 15px; }
        button { cursor: pointer; font-weight: bold; transition: 0.2s; }
        .btn-submit { background-color: #007bff; color: white; border: none; margin-top: 15px; }
        .btn-back { background-color: #6c757d; color: white; border: none; margin-top: 10px; text-decoration: none; display: block; text-align: center; line-height: 1.5; }

        /* 카드 디자인 */
        .appointment-card { border: 1px solid #eee; padding: 20px; border-radius: 12px; margin-top: 20px; background: #fdfdfd; position: relative; }
        .status-complete { color: #28a745; font-weight: bold; }
        .status-cancel { color: #dc3545; font-weight: bold; }
        .btn-cancel-action { background-color: #fff; color: #dc3545; border: 1px solid #dc3545; width: auto; padding: 6px 15px; font-size: 13px; margin-top: 10px;}
        .login-info-box { background-color: #eef7ff; padding: 15px; border-radius: 10px; text-align: center; margin-bottom: 15px; border: 1px dashed #007bff; }

        /* 안내/오류 박스 */
        .msg-box{
            margin-top: 18px;
            padding: 14px 16px;
            border-radius: 12px;
            text-align: center;
            font-weight: 700;
        }
        .msg-info{
            background: #f1f7ff;
            border: 1px solid #d6e7ff;
            color: #1d4ed8;
        }
        .msg-error{
            background: #fff4f4;
            border: 1px solid #ffd6d6;
            color: #dc3545;
        }

        /* 버튼 2개 나란히 */
        .btn-row{
            display: flex;
            gap: 10px;
            margin-top: 14px;
        }
        .btn-half{
            flex: 1;
            padding: 12px;
            border-radius: 8px;
            border: none;
            cursor: pointer;
            font-weight: 800;
            font-size: 15px;
            margin-top: 0;
        }
        .btn-gray{ background: #6c757d; color: #fff; }
        .btn-dark{ background: #343a40; color: #fff; }
        .btn-blue{ background: #007bff; color: #fff; }
        .btn-gray:hover, .btn-dark:hover, .btn-blue:hover{ filter: brightness(0.95); }

        @media (max-width: 520px){
            .btn-row{ flex-direction: column; }
        }
    </style>
</head>
<body>
<div class="container">
    <h1>진료 예약 조회</h1>

    <%-- 서버 message가 있으면 표시 --%>
    <% if (hasMessage) { %>
        <div class="msg-box msg-info"><%= escHtml(message) %></div>
    <% } %>

    <%-- 1) 조회 전: 결과가 없을 때만 비밀번호 입력창 표시 --%>
    <% if(!hasResults && !searched) { %>
        <form action="appointment-lookup_back.jsp" method="post">
            <input type="hidden" name="action" value="search">

            <% if(isLoggedIn) { %>
                <div class="login-info-box">
                    <strong><%= escHtml(sessionName) %></strong>님 예약 내역 조회
                    <br><small>본인 확인을 위해 <b>로그인 비밀번호</b>를 입력해주세요.</small>
                </div>

                <input type="hidden" name="searchName" value="<%= escAttr(sessionName) %>">

                <label>로그인 비밀번호 입력</label>
                <input type="password" name="searchPassword" placeholder="비밀번호를 입력하세요" required>
                <button type="submit" class="btn-submit">조회하기</button>
            <% } else { %>
                <div class="login-info-box">로그인이 필요합니다.</div>
                <button type="button" class="btn-back" onclick="location.href='<%= escAttr(cp) %>/login/login.jsp'">로그인 하러가기</button>
            <% } %>
        </form>
    <% } %>

    <%-- 2) 조회 후: 결과 목록 표시 --%>
    <% if(hasResults) { %>
        <div class="login-info-box" style="background-color: #f8f9fa; border: 1px solid #ddd;">
            <strong><%= escHtml(sessionName) %></strong>님의 예약 목록입니다.
        </div>

        <h2>조회 결과</h2>

        <% for(Map<String, String> apt : searchResults) {
            String aptId = (apt != null ? apt.get("id") : null);
            if (aptId == null) aptId = "";
            String aptStatus = (apt != null ? apt.get("status") : null);
            if (aptStatus == null) aptStatus = "";
        %>
            <div class="appointment-card" id="card-<%= escAttr(aptId) %>">
                <p><b>성함:</b> <%= escHtml(apt.get("name")) %></p>
                <p><b>진료과목:</b> <%= escHtml(apt.get("department")) %></p>
                <p><b>예약일시:</b> <%= escHtml(apt.get("appt_date")) %> <%= escHtml(apt.get("appt_time")) %></p>
                <p><b>상태:</b>
                    <span id="status-<%= escAttr(aptId) %>" class="<%= "예약완료".equals(aptStatus) ? "status-complete" : "status-cancel" %>">
                        ● <%= escHtml(aptStatus) %>
                    </span>
                </p>
                <% if (apt.get("symptom") != null && !apt.get("symptom").trim().isEmpty()) { %>
                    <p><b>증상:</b> <%= escHtml(apt.get("symptom")) %></p>
                <% } %>

                <%-- 예약완료 상태일 때만 취소 버튼 표시 --%>
                <% if("예약완료".equals(aptStatus)) { %>
                    <button type="button" class="btn-cancel-action"
                            onclick="cancelAppointment('<%= escJs(aptId) %>', this)">예약 취소 신청</button>
                <% } %>
            </div>
        <% } %>

        <div class="btn-row" style="margin-top: 26px;">
            <button type="button" class="btn-half btn-blue"
                    onclick="location.href='appointment-lookup.jsp'">다시 조회하기</button>
            <button type="button" class="btn-half btn-dark"
                    onclick="location.href='<%= escAttr(cp) %>/index.jsp'">메인으로 돌아가기</button>
        </div>

    <% } else if(searched) { %>
        <%-- 3) 조회 실패: 오류 메시지 박스 + 버튼 나란히 --%>
        <div class="msg-box msg-error" style="margin-top:30px;">
            비밀번호가 틀렸거나 예약 내역이 없습니다.
        </div>

        <div class="btn-row">
            <button type="button" class="btn-half btn-gray"
                    onclick="location.href='appointment-lookup.jsp'">다시 시도</button>
            <button type="button" class="btn-half btn-dark"
                    onclick="location.href='<%= escAttr(cp) %>/index.jsp'">메인으로 돌아가기</button>
        </div>
    <% } else { %>
        <%-- 4) 그 외 기본 상태(필요 시) --%>
        <button class="btn-back" onclick="location.href='<%= escAttr(cp) %>/index.jsp'">메인으로 돌아가기</button>
    <% } %>

</div>

<script>
function cancelAppointment(id, btn) {
    if(!confirm('정말로 이 예약을 취소하시겠습니까?')) return;

    fetch('appointment-lookup_back.jsp', {
        method: 'POST',
        headers: {'Content-Type': 'application/x-www-form-urlencoded'},
        body: 'action=cancel_ajax&appointmentId=' + encodeURIComponent(id)
    })
    .then(response => response.text())
    .then(data => {
        if(data.trim() === "SUCCESS") {
            alert('예약이 정상적으로 취소되었습니다.');

            const statusSpan = document.getElementById('status-' + id);
            if(statusSpan) {
                statusSpan.innerText = '● 취소됨';
                statusSpan.className = 'status-cancel';
            }
            btn.style.display = 'none';
        } else {
            alert('취소 처리에 실패했습니다. 다시 시도해주세요.');
        }
    })
    .catch(error => {
        console.error('Error:', error);
        alert('서버 연결 중 오류가 발생했습니다.');
    });
}
</script>

</body>
</html>

