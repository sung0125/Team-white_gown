<%@ page language="java" contentType="text/html; charset=UTF-8" pageEncoding="UTF-8"%>
<!DOCTYPE html>
<html>
<head>
    <meta charset="UTF-8">
    <title>예약 관리 달력</title>
    <script src='https://cdn.jsdelivr.net/npm/fullcalendar@6.1.8/index.global.min.js'></script>
    <script src="https://cdn.tailwindcss.com"></script>
    <style>
        @import url('https://cdn.jsdelivr.net/gh/orioncactus/pretendard/dist/web/static/pretendard.css');
        body { font-family: 'Pretendard', sans-serif; background-color: #f8fafc; }
        #calendar { background: white; padding: 20px; border-radius: 12px; box-shadow: 0 4px 6px -1px rgb(0 0 0 / 0.1); }
	/* 일정 바 디자인 수정 */
	.fc-event {
    	    border: none !important;
    	    padding: 2px 4px !important;
    	    border-radius: 6px !important;
    	    margin: 1px 0 !important;
    	    cursor: pointer;
    	    transition: transform 0.1s ease;
	}

	.fc-event:hover {
    	    transform: scale(1.02);
    	    filter: brightness(0.9);
	}

	/* 시간 표시 숨기기 (공간 확보) */
	.fc-event-time {
    	    display: none !important;
	}

	/* 달력 칸 높이 조절 */
	.fc-daygrid-day-frame {
    	    min-height: 100px !important;
	}
    </style>
</head>
<body class="p-8">
    <div class="max-w-5xl mx-auto">
        <div class="flex justify-between items-center mb-6">
            <h1 class="text-2xl font-black text-gray-800">📅 예약 일정 확인</h1>
            <div class="flex gap-2">
                <select id="deptFilter" class="border p-2 rounded-lg text-sm" onchange="calendar.refetchEvents()">
                    <option value="">전체</option>
                    <option value="내과">내과</option>
                    <option value="외과">외과</option>
                    <option value="정형외과">정형외과</option>
		    <option value="신경외과">신경외과</option>
		    <option value="소아과">소아과</option>
		    <option value="산부인과">산부인과</option>
		    <option value="안과">안과</option>
		    <option value="이비인후과">이비인후과</option>
		    <option value="피부과">피부과</option>
                </select>
                <a href="mypage.jsp" class="bg-gray-100 px-4 py-2 rounded-lg text-sm font-bold">뒤로가기</a>
            </div>
        </div>

        <div id='calendar'></div>
    </div>

    <script>
	document.addEventListener('DOMContentLoaded', function () {
	    const calendarEl = document.getElementById('calendar');

	    window.calendar = new FullCalendar.Calendar(calendarEl, {
		initialView: 'dayGridMonth',
		locale: 'ko',
		height: 'auto',

		headerToolbar: {
		    left: 'prev,next today',
		    center: 'title',
		    right: 'dayGridMonth,timeGridWeek,timeGridDay'
		},

		events: function (info, successCallback, failureCallback) {
		    const dept = document.getElementById('deptFilter').value;

		    const params = new URLSearchParams({
			start: info.startStr,
			end: info.endStr,
			dept: dept
		    });

		    fetch('getAppointmentJson.jsp?' + params.toString())
		    .then(res => res.json())
		    .then(data => {successCallback(data);})
		    .catch(err => {
			console.error(err);
			failureCallback(err);
		    });
		},

		eventClick: function (info) {
		    const e = info.event;

		    alert(
			'환자명: ' + e.title + '\n' +
			'예약시간: ' + e.start.toLocaleString() + '\n' +
			'상태: ' + e.extendedProps.status + '\n' +
			'증상: ' + e.extendedProps.symptom
		    );
		}
	    });

	    calendar.render();
	});
    </script>
</body>
</html>
